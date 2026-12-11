import 'package:flutter/material.dart';

import 'ecodiet_api.dart';

/// Modèle partagé pour une recette (utilisé dans les favoris et les dossiers)
class FavoriteRecipe {
  final String id;
  final String title;
  final String category;
  final String duration;
  final String? imageUrl;

  FavoriteRecipe({
    required this.id,
    required this.title,
    required this.category,
    required this.duration,
    this.imageUrl,
  });
}

/// Favoris affichés : la seule source lue par les écrans (cœurs, liste des
/// favoris). Rempli par l'accueil à partir de l'API ; [setFavorite] est le
/// seul geste « ajouter ou retirer ».
class FavoritesService extends ChangeNotifier {
  static final FavoritesService _instance = FavoritesService._internal();
  factory FavoritesService() => _instance;
  FavoritesService._internal();

  final List<FavoriteRecipe> _favorites = [];

  List<FavoriteRecipe> get favorites => List.unmodifiable(_favorites);
  int get count => _favorites.length;

  bool isFavorite(String id) => _favorites.any((r) => r.id == id);

  void addFavorite(FavoriteRecipe recipe) {
    if (!isFavorite(recipe.id)) {
      _favorites.add(recipe);
      notifyListeners();
    }
  }

  void removeFavorite(String id) {
    _favorites.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  void clear() {
    _favorites.clear();
    notifyListeners();
  }

  /// Ajoute ou retire un favori : l'écran change tout de suite, puis l'API
  /// l'enregistre (appareil et compte). Retourne la réponse de l'API.
  /// Sans session, rien ne change et `false` est renvoyé : un favori n'est
  /// gardé nulle part hors compte.
  Future<bool> setFavorite(
      FavoriteRecipe recipe, bool favorite, EcoDietApi api) async {
    if (!api.isLoggedIn) return false;
    if (favorite) {
      addFavorite(recipe);
    } else {
      removeFavorite(recipe.id);
    }
    return api.toggleFavorite(recipe.id, favorite: favorite);
  }
}
