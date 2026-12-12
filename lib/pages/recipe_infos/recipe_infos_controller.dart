import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/recipe.dart';
import '../../models/user.dart';
import '../../services/ecodiet_api.dart';
import '../../services/favorites_service.dart';
import '../../utils/app_log.dart';
import 'recipe_content.dart';

/// Ce qu'a donné la création d'un dossier depuis la fiche.
enum FolderCreation {
  /// Dossier créé, recette dedans.
  done,

  /// Rien n'est enregistré.
  refused,

  /// Dossier créé, mais la recette n'a pas pu y entrer.
  recipeNotAdded,
}

/// État et actions de la fiche recette. L'API est injectable pour les tests.
class RecipeInfosController extends ChangeNotifier {
  RecipeInfosController(
      {required this.recipeId, this.fallbackType, EcoDietApi? api})
      : _api = api ?? EcoDietApi() {
    _wasFavorite = isFavorite;
    _accountId = _api.currentUser?.userId;
    FavoritesService().addListener(_onFavoritesChanged);
  }

  final String? recipeId;

  /// Type de plat de la carte d'où l'on vient (voir [RecipeContent]).
  final String? fallbackType;
  final EcoDietApi _api;
  bool _disposed = false;

  bool _isLoading = true;
  RecipeContent? _content;
  List<UserFolder> _folders = const [];
  late bool _wasFavorite;

  /// Compte dont les dossiers sont affichés.
  String? _accountId;

  bool get isLoading => _isLoading;

  /// La recette, ou `null` si elle n'a pas pu être lue.
  RecipeContent? get content => _content;
  List<UserFolder> get folders => List.unmodifiable(_folders);

  bool get isLoggedIn => _api.isLoggedIn;
  bool get canSetGoal => _api.canSetGoal;
  bool get isFavorite {
    final id = recipeId;
    return id != null && FavoritesService().isFavorite(id);
  }

  /// Lit la recette ; à rappeler pour réessayer.
  Future<void> load() async {
    if (!_isLoading) {
      _isLoading = true;
      _notify();
    }
    final id = recipeId;
    if (id != null) {
      // La fiche n'attend pas les données du compte, lues en même temps.
      final (details, _) = await (_readRecipe(id), _readAccount()).wait;
      _content = details == null
          ? null
          : RecipeContent(details, fallbackType: fallbackType);
    }
    _isLoading = false;
    _notify();
  }

  Future<RecipeDetails?> _readRecipe(String id) async {
    try {
      return await _api.getRecipeDetails(id);
    } catch (error, stack) {
      appLog.w('Fiche recette non lue', error: error, stackTrace: stack);
      return null;
    }
  }

  /// Relit les données du compte s'il a changé depuis l'ouverture : la
  /// personne s'est connectée depuis la fiche, puis y est revenue.
  Future<void> refreshAccount() async {
    final id = _api.currentUser?.userId;
    if (id == _accountId) return;
    _accountId = id;
    _folders = const [];
    try {
      // Déjà lus pour le compte d'avant (ou sans compte) : à remplacer.
      final favorites = await _api.getFavoriteIds();
      if (id == _accountId) FavoritesService().replaceAll(favorites);
    } catch (error, stack) {
      // L'accueil, ouvert après la connexion, les relit aussi.
      appLog.w('Favoris non relus', error: error, stackTrace: stack);
    }
    await _readAccount();
    _notify();
  }

  /// Fiche ouverte directement (lien) : favoris, dossiers et objectif du
  /// compte ne sont peut-être pas encore lus.
  Future<void> _readAccount() async {
    if (canSetGoal) unawaited(_api.loadGoal());
    try {
      await FavoritesService().ensureLoaded(_api);
      final account = _accountId;
      final folders = await _api.getFolders();
      if (account == _accountId) _folders = folders;
    } catch (error, stack) {
      // Sans eux, la recette reste lisible.
      appLog.w('Favoris ou dossiers non lus', error: error, stackTrace: stack);
    }
  }

  /// Ajoute aux favoris ou retire. Le cœur change tout de suite ; en cas de
  /// refus il revient à l'état d'avant et `false` est renvoyé.
  Future<bool> toggleFavorite() async {
    final id = recipeId;
    if (id == null) return false;
    return FavoritesService().setFavorite(id, !isFavorite, _api);
  }

  Future<bool> addToFolder(UserFolder folder) async {
    final (id, folderId) = (recipeId, folder.folderId);
    if (id == null || folderId == null) return false;
    return _api.addRecipeToFolder(folderId, id);
  }

  /// Crée un dossier et y met la recette.
  Future<FolderCreation> createFolder(String label, int colorValue) async {
    final result =
        await _api.createFolder(label: label, colorValue: colorValue);
    final folder = result.data;
    if (!result.isSuccess || folder == null) return FolderCreation.refused;
    _folders = [..._folders, folder];
    final added = await addToFolder(folder);
    _notify();
    return added ? FolderCreation.done : FolderCreation.recipeNotAdded;
  }

  /// Favori ajouté ou retiré, ici ou sur une autre page.
  void _onFavoritesChanged() {
    if (isFavorite == _wasFavorite) return;
    _wasFavorite = isFavorite;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    FavoritesService().removeListener(_onFavoritesChanged);
    super.dispose();
  }
}
