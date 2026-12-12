import 'dart:async';
import 'package:flutter/foundation.dart';

import '../../models/quiz.dart' show Quiz;
import '../../models/recette.dart';
import '../../models/taste_profile.dart';
import '../../models/user.dart' show UserPreferences;
import '../../services/ecodiet_api.dart';
import '../../services/favorites_service.dart';
import '../../services/goal_fit.dart';
import '../../utils/app_log.dart';
import '../../utils/text_labels.dart';
import '../../services/taste_recommendation.dart';
import '../../models/home_models.dart';
import '../../services/recipe_filtering.dart';

/// Données brutes de l'accueil gardées en mémoire entre deux visites.
/// Quiz et préférences gardés entre deux affichages de l'accueil. Le
/// catalogue (vignettes, ingrédients) n'est pas gardé ici : l'API le garde en
/// cache, une seule fois pour toute l'app (`invalidateCatalogCache`).
class _HomeDataCache {
  final DateTime fetchedAt;
  final List<Quiz> quizzes;

  /// `null` si elles n'ont pas pu être lues ; ces données ne vont alors pas
  /// dans le cache.
  final UserPreferences? userPreferences;

  /// Compte à qui appartiennent ces préférences (null hors session) : le
  /// cache ne sert jamais à un autre compte, pour ne pas lui prêter les
  /// allergies ou le régime du précédent.
  final String? owner;

  _HomeDataCache({
    required this.fetchedAt,
    required this.quizzes,
    required this.userPreferences,
    required this.owner,
  });

  /// Même contenu, horodaté maintenant (renouvelé à chaque affichage).
  _HomeDataCache touched() => _HomeDataCache(
        fetchedAt: DateTime.now(),
        quizzes: quizzes,
        userPreferences: userPreferences,
        owner: owner,
      );
}

/// État de l'accueil : chargement, recherche, filtres, tri et pagination.
///
/// Sans dépendance aux widgets : l'API est injectée, ce qui permet de tester
/// le comportement avec une fausse implémentation.
class HomeController extends ChangeNotifier {
  HomeController({EcoDietApi? api}) : _api = api ?? EcoDietApi() {
    currentGoal.addListener(_onGoalChanged);
  }

  static const int recipesPerPage = 25;
  static const Duration _memoryCacheTtl = Duration(minutes: 3);
  static _HomeDataCache? _memoryCache;

  /// Vide le cache partagé : quiz et préférences seront relus au prochain
  /// affichage de l'accueil (le catalogue, lui, se vide dans l'API).
  static void invalidateCache() {
    _memoryCache = null;
    _cacheGeneration++;
  }

  /// Change à chaque [invalidateCache] : un chargement commencé avant ne
  /// remet pas d'anciennes préférences dans le cache.
  static int _cacheGeneration = 0;

  final EcoDietApi _api;
  bool _disposed = false;

  List<RecipeDisplayModel> _recipeSource = [];
  List<RecipeDisplayModel> _recommendedRecipes = [];
  List<RecipeDisplayModel> _visibleRecipes = [];
  List<QuizPreview> _quizzes = [];
  bool _isLoading = true;
  int _recipePage = 0;
  int _filteredRecipeCount = 0;
  bool _hasNextRecipePage = false;
  String? _loadWarning;
  bool _recommendationsUnavailable = false;
  List<String> _ingredientOptionsFromRef = [];
  List<String> _dietOptionsFromRef = [];
  TasteProfile? _tasteProfile;
  Map<String, List<IngredientPreference>> _reasons = const {};
  Set<String> _alreadyLiked = const {};
  List<IngredientPreference> _ingredientPreferences = const [];

  String _searchQuery = '';
  RecipeFilters _filters = RecipeFilters.empty();
  RecipeSortMode _sortMode = RecipeSortMode.pertinence;

  // ── Lecture ────────────────────────────────────────────────────────────────

  bool get isLoading => _isLoading;
  String? get loadWarning => _loadWarning;

  /// Vrai si régime et allergies n'ont pas pu être lus : rien n'est alors
  /// recommandé, plutôt qu'une recette à laquelle la personne est allergique.
  /// Faux quand les recommandations sont masquées de toute façon.
  bool get recommendationsUnavailable =>
      _recommendationsUnavailable && _showsRecommendations;
  bool get hasRecipes => _recipeSource.isNotEmpty;
  List<QuizPreview> get quizzes => _quizzes;
  String get searchQuery => _searchQuery;
  RecipeFilters get filters => _filters;
  RecipeSortMode get sortMode => _sortMode;

  /// Objectif de la personne connectée : filtre et tri « mon objectif ».
  UserGoal? get goal => currentGoal.value;
  bool get hasActiveFilters => _filters.hasAny;
  int get activeFiltersCount => _filters.activeCount;
  bool get isLoggedIn => _api.isLoggedIn;

  /// « Bonjour Ana 👋 », ou « Bonjour 👋 » hors session.
  String get greeting {
    final prenom = (_api.currentUser?.prenom ?? '').trim();
    return prenom.isEmpty ? 'Bonjour 👋' : 'Bonjour $prenom 👋';
  }

  /// Vrai si l'utilisateur a déjà fait le swipe de goûts.
  bool get hasTasteProfile => _tasteProfile != null && !_tasteProfile!.isEmpty;

  /// Ingrédients préférés (pourcentages), recalculés depuis les swipes.
  List<IngredientPreference> get ingredientPreferences =>
      _ingredientPreferences;

  /// « Pourquoi cette recette » : « Déjà aimée » pour une recette aimée au
  /// swipe, sinon les ingrédients aimés qu'elle contient.
  String? recommendationReasonFor(String recipeId) =>
      _alreadyLiked.contains(recipeId)
          ? 'Déjà aimée'
          : recommendationReason(_reasons[recipeId]);

  /// Recommandations, masquées dès qu'une recherche ou un filtre est actif.
  /// Cachées pendant une recherche, un filtre ou un tri : la liste qui en
  /// résulte passe alors en haut de la page, là où on la voit.
  List<RecipeDisplayModel> get recommendedRecipes =>
      _showsRecommendations ? _recommendedRecipes : [];

  bool get _showsRecommendations =>
      _searchQuery.isEmpty && !hasActiveFilters && !isSorted;

  /// Un tri autre que « Pertinence » est choisi.
  bool get isSorted => _sortMode != RecipeSortMode.pertinence;

  /// Recettes de la page courante, après recherche, filtres et tri.
  List<RecipeDisplayModel> get visibleRecipes => _visibleRecipes;

  int get filteredRecipeCount => _filteredRecipeCount;
  int get recipePage => _recipePage;
  int get totalRecipePages => _filteredRecipeCount == 0
      ? 1
      : ((_filteredRecipeCount - 1) ~/ recipesPerPage) + 1;
  bool get canGoPrevious => _recipePage > 0 && !_isLoading;
  bool get canGoNext => _hasNextRecipePage && !_isLoading;

  /// Noms tels qu'écrits dans les recettes, accents compris : ils servent à
  /// remettre les accents des libellés de filtre ([withAccents]).
  Iterable<String> _namesOf(List<String> Function(RecipeDisplayModel) field) =>
      _recipeSource.expand(field);

  List<String> get ingredientOptions {
    if (_ingredientOptionsFromRef.isNotEmpty) return _ingredientOptionsFromRef;
    final fromData = _recipeSource
        .expand((r) => r.ingredients)
        .map(ingredientFilterLabel)
        .where((e) => e.isNotEmpty)
        .toSet();
    return fromData.isNotEmpty
        ? withAccents(fromData, _namesOf((r) => r.ingredients))
        : fallbackIngredients;
  }

  List<String> get utensilOptions {
    final fromData = _recipeSource
        .expand((r) => r.utensils)
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    fromData.sort();
    return fromData.isNotEmpty ? fromData : fallbackUtensils;
  }

  /// Types de plat et régimes, en français (« Entrée », « Végétarien »).
  List<String> get dietOptions {
    if (_dietOptionsFromRef.isNotEmpty) return _dietOptionsFromRef;
    final labels = _recipeSource
        .expand(
            (r) => [typeDisplayLabel(r.category), dietDisplayLabel(r.diets)])
        .where((e) => e.isNotEmpty);
    return withAccents({...fallbackDiets, ...labels}, const []);
  }

  List<String> get allergenOptions {
    final fromData = _recipeSource
        .expand((r) => r.allergens)
        .map(allergenDisplayLabel)
        .where((e) => e.isNotEmpty)
        .toSet();
    return fromData.isNotEmpty
        ? withAccents(fromData, const [])
        : fallbackAllergens;
  }

  // ── Actions ────────────────────────────────────────────────────────────────

  void setSearchQuery(String value) {
    _searchQuery = value.toLowerCase().trim();
    _recompute(resetPage: true);
  }

  void applyFilters(RecipeFilters filters) {
    _filters = filters;
    _recompute(resetPage: true);
  }

  /// Nombre de recettes que donneraient ces filtres avec la recherche en
  /// cours : affiché sur le bouton du panneau avant de valider.
  int countMatching(RecipeFilters filters) {
    final goal = currentGoal.value;
    return _recipeSource
        .where((r) => matchesSearch(r, _searchQuery))
        .where((r) => matchesFilters(r, filters, goal: goal))
        .length;
  }

  void setSortMode(RecipeSortMode mode) {
    _sortMode = mode;
    _recompute(resetPage: true);
  }

  /// Le filtre et le tri « mon objectif » dépendent de l'objectif choisi.
  void _onGoalChanged() {
    if (_filters.goalFitOnly || _sortMode == RecipeSortMode.objectif) {
      _recompute(resetPage: true);
    } else {
      _notify();
    }
  }

  void goToPage(int page) {
    if (page < 0 || page == _recipePage || _isLoading) return;
    _recipePage = page;
    _recompute();
  }

  Future<void> load({bool forceRefresh = false}) async {
    // Lecture locale peu coûteuse : relue à chaque affichage pour prendre en
    // compte un swipe fait entre-temps, même quand les recettes sont en cache.
    // Lancée en parallèle du reste : elle synchronise aussi les swipes avec
    // le serveur et ne doit pas retarder le chargement des recettes.
    final tasteFuture = _loadTasteProfile();
    // Objectif de la personne connectée, pour la pastille « Pour toi » des
    // cartes : lu une fois par compte, sans retarder l'accueil.
    unawaited(_api.loadGoal());

    final owner = _cacheOwner;
    final cache = _memoryCache;
    final generation = _cacheGeneration;
    final cached = !forceRefresh &&
        cache != null &&
        cache.owner == owner &&
        DateTime.now().difference(cache.fetchedAt) < _memoryCacheTtl;
    if (forceRefresh) _api.invalidateCatalogCache();
    if (!cached) {
      _isLoading = true;
      _notify();
    }

    try {
      // Tout le catalogue (en cache dans l'API) ; 25 cartes affichées.
      final results = await Future.wait([
        _api.getAllRecettesPreview(),
        _api.getFavoriteIds(),
        _api.getAllIngredients(),
        if (!cached) _api.getAllQuizzes(),
        if (!cached) _readPreferences(),
      ]);
      _tasteProfile = await tasteFuture;

      final data = cached
          ? cache.touched()
          : _HomeDataCache(
              fetchedAt: DateTime.now(),
              quizzes: results[3] as List<Quiz>,
              userPreferences: results[4] as UserPreferences?,
              owner: owner,
            );
      if (data.userPreferences != null && generation == _cacheGeneration) {
        _memoryCache = data;
      }
      _apply(
        results[0] as List<RecettePreview>,
        results[2] as List<Ingredient>,
        data,
        results[1] as Set<String>,
      );
      await _applyPendingFavorites();
    } catch (error, stack) {
      appLog.w('Erreur chargement accueil', error: error, stackTrace: stack);
      _tasteProfile = await tasteFuture;
      _isLoading = false;
      _loadWarning =
          'Les recettes n\'ont pas pu être chargées. Réessaie dans quelques instants.';
      _notify();
    }
  }

  // ── Interne ────────────────────────────────────────────────────────────────

  /// Identifiant du compte connecté pour le cache (null hors session).
  String? get _cacheOwner {
    final user = _api.currentUser;
    return user == null ? null : (user.userId ?? user.email);
  }

  /// `null` si elles sont illisibles : le catalogue s'affiche quand même.
  Future<UserPreferences?> _readPreferences() async {
    try {
      return await _api.getUserPreferences();
    } catch (error, stack) {
      appLog.w('Préférences illisibles', error: error, stackTrace: stack);
      return null;
    }
  }

  Future<TasteProfile?> _loadTasteProfile() async {
    try {
      return await _api.getTasteProfile();
    } catch (error, stack) {
      // Sans lui, l'accueil s'affiche avec des recommandations générales.
      appLog.w('Profil de goûts illisible', error: error, stackTrace: stack);
      return null;
    }
  }

  /// Ajoute aux favoris les « coups de cœur » du swipe fait à l'inscription
  /// (avant connexion), puis les retire du profil.
  Future<void> _applyPendingFavorites() async {
    final profile = _tasteProfile;
    if (profile == null ||
        profile.pendingFavoriteIds.isEmpty ||
        !_api.isLoggedIn) {
      return;
    }
    final known = {for (final r in _recipeSource) r.id};
    // Refusés par le serveur : gardés en attente, réessayés plus tard.
    final failed = await FavoritesService()
        .addFavorites(profile.pendingFavoriteIds.where(known.contains), _api);
    _tasteProfile = await _api
        .saveTasteProfile(profile.copyWith(pendingFavoriteIds: failed));
    _notify();
  }

  void _apply(List<RecettePreview> previews, List<Ingredient> ingredientRefs,
      _HomeDataCache data, Set<String> favoriteIds) {
    final models =
        previews.map((r) => RecipeDisplayModel.fromPreview(r)).toList();

    FavoritesService().replaceAll(favoriteIds);

    _loadWarning = null;
    _recipeSource = models;
    // Libellés de filtre : calculés sans accents pour regrouper les
    // variantes, puis réaccentués d'après les noms des recettes.
    _ingredientOptionsFromRef = withAccents(
      ingredientRefs
          .map((i) => ingredientFilterLabel(i.nomIngredient))
          .where((v) => v.isNotEmpty),
      [
        ...ingredientRefs.map((i) => i.nomIngredient),
        ..._namesOf((r) => r.ingredients),
      ],
    );
    _dietOptionsFromRef = withAccents(
        [
          ...models.map((m) => typeDisplayLabel(m.category)),
          ...models.map((m) => dietDisplayLabel(m.diets)),
        ].where((v) => v.isNotEmpty),
        const []);
    // Filtres stricts (allergies, régime du profil) d'abord, puis classement
    // selon les swipes : pourcentages par ingrédient + type, régime, durée.
    // Sans les filtres du panneau : les recommandations sont masquées tant
    // qu'un filtre est actif, et doivent être complètes une fois retiré.
    final preferences = data.userPreferences;
    _recommendationsUnavailable = preferences == null;
    final recommendations = rankRecommendations(
      preferences == null
          ? const []
          : buildRecommendedRecipes(models, preferences),
      _tasteProfile,
      catalog: models,
    );
    _recommendedRecipes = recommendations.recipes.take(10).toList();
    _reasons = recommendations.reasons;
    _alreadyLiked = recommendations.alreadyLiked;
    _ingredientPreferences = recommendations.preferences;
    _quizzes = data.quizzes
        .map((q) => QuizPreview(
              id: q.quizId?.toString() ?? '',
              title: q.title,
              description: q.description ?? '',
              imageUrl: q.imageUrl,
            ))
        .toList();
    _isLoading = false;
    _recompute();
  }

  void _recompute({bool resetPage = false}) {
    if (resetPage) _recipePage = 0;

    final goal = currentGoal.value;
    final matching = sortRecipes(
      _recipeSource
          .where((r) => matchesSearch(r, _searchQuery))
          .where((r) => matchesFilters(r, _filters, goal: goal))
          .toList(),
      _sortMode,
      goal: goal,
    );

    final maxPage =
        matching.isEmpty ? 0 : (matching.length - 1) ~/ recipesPerPage;
    if (_recipePage > maxPage) _recipePage = maxPage;

    final start = _recipePage * recipesPerPage;
    _visibleRecipes = matching.skip(start).take(recipesPerPage).toList();
    _filteredRecipeCount = matching.length;
    _hasNextRecipePage = start + recipesPerPage < matching.length;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    currentGoal.removeListener(_onGoalChanged);
    super.dispose();
  }
}
