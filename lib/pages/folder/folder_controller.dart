import 'package:flutter/foundation.dart';

import '../../models/home_models.dart';
import '../../models/recette.dart';
import '../../services/ecodiet_api.dart';
import '../../services/favorites_service.dart';
import '../../utils/app_log.dart';

/// Identifiant de route du dossier virtuel « Favoris ».
const favoritesFolderId = 'favorites';

/// « 1 recette », « 3 recettes » (en-têtes compacts).
String recipeCountShort(int count) => '$count recette${count > 1 ? 's' : ''}';

/// « Aucune recette », « 1 recette », « 2 recettes » (hero mobile).
String recipeCountLong(int count) {
  if (count == 0) return 'Aucune recette';
  return '$count recette${count > 1 ? 's' : ''}';
}

/// Contenu d'un dossier (ou des favoris). L'API est injectable pour les tests.
class FolderController extends ChangeNotifier {
  FolderController({required this.folderId, EcoDietApi? api})
      : _api = api ?? EcoDietApi() {
    // Favoris : la liste suit FavoritesService, la seule source, même quand
    // un favori est retiré ou ajouté depuis une autre page.
    if (isFavorites) FavoritesService().addListener(_onFavoritesChanged);
  }

  /// `null`, [favoritesFolderId] ou l'identifiant numérique d'un dossier.
  final String? folderId;
  final EcoDietApi _api;
  bool _disposed = false;

  bool _isLoading = true;
  final List<RecipeDisplayModel> _recipes = [];

  bool get isFavorites => folderId == favoritesFolderId;
  bool get isLoading => _isLoading;
  List<RecipeDisplayModel> get recipes => List.unmodifiable(_recipes);

  int? get _numericId => int.tryParse(folderId ?? '');

  Future<void> load() async {
    try {
      final List<RecettePreview> result;
      if (isFavorites) {
        // Fiche ou dossier ouvert avant l'accueil : les cœurs suivent aussi
        // les favoris du compte.
        await FavoritesService().ensureLoaded(_api);
        result = await _api.getFavorites();
      } else if (_numericId != null) {
        result = await _api.getRecipesInFolder(_numericId!);
      } else {
        result = const [];
      }
      _recipes
        ..clear()
        ..addAll(result.map(RecipeDisplayModel.fromPreview));
    } catch (error, stack) {
      appLog.w('Erreur chargement dossier $folderId',
          error: error, stackTrace: stack);
    }
    _isLoading = false;
    _notify();
  }

  /// Position de chaque recette retirée, pour la remettre à sa place.
  final Map<String, int> _removedAt = {};

  /// Retire la recette de l'affichage tout de suite, puis côté données. Si
  /// l'envoi échoue, elle revient à sa place et `false` est renvoyé.
  Future<bool> remove(RecipeDisplayModel recipe) async {
    final index = _recipes.indexWhere((r) => r.id == recipe.id);
    if (index < 0) return true;
    _recipes.removeAt(index);
    _removedAt[recipe.id] = index;
    _notify();
    final saved = await _save(recipe.id, inList: false);
    if (!saved) _putBack(recipe);
    return saved;
  }

  /// « Annuler » après un retrait : remet la recette à sa place, à
  /// l'affichage et côté données. Si l'envoi échoue, elle reste retirée et
  /// `false` est renvoyé.
  Future<bool> restore(RecipeDisplayModel recipe) async {
    if (_recipes.any((r) => r.id == recipe.id)) return true;
    final index = _removedAt[recipe.id];
    _putBack(recipe);
    final saved = await _save(recipe.id, inList: true);
    if (!saved) {
      _recipes.removeWhere((r) => r.id == recipe.id);
      if (index != null) _removedAt[recipe.id] = index;
      _notify();
    }
    return saved;
  }

  void _putBack(RecipeDisplayModel recipe) {
    if (_recipes.any((r) => r.id == recipe.id)) return;
    final index = _removedAt.remove(recipe.id) ?? _recipes.length;
    _recipes.insert(index.clamp(0, _recipes.length), recipe);
    _notify();
  }

  Future<bool> _save(String recipeId, {required bool inList}) async {
    if (isFavorites) {
      return FavoritesService().setFavorite(recipeId, inList, _api);
    }
    final folder = _numericId;
    if (folder == null) return false;
    return inList
        ? _api.addRecipeToFolder(folder, recipeId)
        : _api.removeRecipeFromFolder(folder, recipeId);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (isFavorites) FavoritesService().removeListener(_onFavoritesChanged);
    super.dispose();
  }

  /// Favori retiré ou ajouté ailleurs (fiche, accueil) : la liste suit.
  void _onFavoritesChanged() {
    if (_isLoading) return;
    final favorites = FavoritesService();
    final before = _recipes.length;
    _recipes.removeWhere((r) =>
        !favorites.isFavorite(r.id) && !_removedAt.containsKey(r.id));
    final added = favorites.ids.any((id) =>
        !_recipes.any((r) => r.id == id) && !_removedAt.containsKey(id));
    if (added) {
      load();
    } else if (_recipes.length != before) {
      _notify();
    }
  }
}
