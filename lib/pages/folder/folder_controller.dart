import 'package:flutter/foundation.dart';

import '../../models/recette.dart';
import '../../services/ecodiet_api.dart';
import '../../services/favorites_service.dart';
import '../../utils/app_log.dart';

/// Identifiant de route du dossier virtuel « Favoris ».
const favoritesFolderId = 'favorites';

/// Durée courte : « 45' », « 1h », « 1h30' ».
String formatShortDuration(int minutes) {
  if (minutes < 60) return "$minutes'";
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return '${hours}h${rest > 0 ? "$rest'" : ""}';
}

FavoriteRecipe favoriteRecipeFrom(Recette r) {
  final url = r.photo.isEmpty ? '' : recetteImageUrl(r.photo);
  return FavoriteRecipe(
    id: r.recetteId,
    title: r.titre,
    category: 'Recette',
    duration: formatShortDuration(r.dureeMinute),
    imageUrl: url.isEmpty ? null : url,
  );
}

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
  final List<FavoriteRecipe> _recipes = [];

  bool get isFavorites => folderId == favoritesFolderId;
  bool get isLoading => _isLoading;
  List<FavoriteRecipe> get recipes => List.unmodifiable(_recipes);

  int? get _numericId => int.tryParse(folderId ?? '');

  /// Vrai pendant [load] : les changements de favoris qu'il provoque ne
  /// relancent pas un chargement.
  bool _reading = false;

  Future<void> load() async {
    _reading = true;
    try {
      final List<Recette> result;
      if (isFavorites) {
        result = await _api.getFavorites();
      } else if (_numericId != null) {
        result = await _api.getRecipesInFolder(_numericId!);
      } else {
        result = const [];
      }
      _recipes
        ..clear()
        ..addAll(result.map(favoriteRecipeFrom));
      // Favoris lus sur le compte mais pas encore affichés ailleurs : la
      // source unique les connaît aussi.
      if (isFavorites) {
        for (final recipe in _recipes) {
          if (!FavoritesService().isFavorite(recipe.id)) {
            FavoritesService().addFavorite(recipe);
          }
        }
      }
    } catch (error, stack) {
      appLog.w('Erreur chargement dossier $folderId',
          error: error, stackTrace: stack);
    }
    _reading = false;
    _isLoading = false;
    _notify();
  }

  /// Position de chaque recette retirée, pour la remettre à sa place.
  final Map<String, int> _removedAt = {};

  /// Retire la recette de l'affichage tout de suite, puis côté données.
  void remove(FavoriteRecipe recipe) {
    final index = _recipes.indexWhere((r) => r.id == recipe.id);
    if (index < 0) return;
    _recipes.removeAt(index);
    _removedAt[recipe.id] = index;
    _notify();
    if (isFavorites) {
      FavoritesService().setFavorite(recipe, false, _api);
    } else if (_numericId != null) {
      _api.removeRecipeFromFolder(_numericId!, recipe.id);
    }
  }

  /// « Annuler » après un retrait : remet la recette à sa place, à
  /// l'affichage et côté données.
  void restore(FavoriteRecipe recipe) {
    if (_recipes.any((r) => r.id == recipe.id)) return;
    final index = _removedAt.remove(recipe.id) ?? _recipes.length;
    _recipes.insert(index.clamp(0, _recipes.length), recipe);
    _notify();
    if (isFavorites) {
      FavoritesService().setFavorite(recipe, true, _api);
    } else if (_numericId != null) {
      _api.addRecipeToFolder(_numericId!, recipe.id);
    }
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

  void _onFavoritesChanged() {
    if (_isLoading || _reading) return;
    final favorites = FavoritesService();
    final before = _recipes.length;
    _recipes.removeWhere((r) => !favorites.isFavorite(r.id));
    final added = favorites.favorites
        .any((f) => !_recipes.any((r) => r.id == f.id));
    if (added) {
      load();
    } else if (_recipes.length != before) {
      _notify();
    }
  }
}
