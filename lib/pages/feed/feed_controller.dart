import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/recipe_display.dart';
import '../../services/ecodiet_api.dart';
import '../../services/favorites_service.dart';
import '../../services/review_service.dart' show ReviewService;
import '../../services/social_service.dart';

/// Recettes du fil, ou suggestions tant qu'il est vide. Se recharge après un
/// abonnement ou un avis. L'API est injectable pour les tests.
class FeedController extends ChangeNotifier {
  FeedController({EcoDietApi? api}) : _api = api ?? EcoDietApi() {
    SocialService.changes.addListener(load);
    ReviewService.changes.addListener(load);
  }

  final EcoDietApi _api;
  bool _disposed = false;

  List<RecipeDisplayModel> _feed = const [];
  List<RecipeDisplayModel> _suggestions = const [];
  bool _isLoading = true;
  String? _error;

  /// Recettes des comptes suivis, de la plus récente à la plus ancienne.
  List<RecipeDisplayModel> get feed => _feed;

  /// Dernières recettes des membres, lues seulement si [feed] est vide.
  List<RecipeDisplayModel> get suggestions => _suggestions;
  bool get isLoading => _isLoading;

  /// Message prêt à afficher, ou `null`.
  String? get error => _error;

  /// Le fil demande un compte. Relu à chaque appel, jamais gardé : la session
  /// peut s'ouvrir ou se fermer pendant que la page est affichée.
  bool get hasAccess => _api.social != null;
  bool get isLoggedIn => _api.isLoggedIn;

  /// Premier affichage : l'objectif (badge des recettes), puis le fil.
  Future<void> start() {
    unawaited(_api.loadGoal());
    return load();
  }

  Future<void> load() async {
    if (!hasAccess) {
      _isLoading = false;
      _notify();
      return;
    }
    // Des recettes déjà affichées le restent pendant la lecture.
    _isLoading = _feed.isEmpty && _suggestions.isEmpty;
    _error = null;
    _notify();
    try {
      // Le cœur lit FavoritesService directement : pas besoin des favoris ici.
      final feed = (await _api.getFollowingFeed())
          .map(RecipeDisplayModel.fromPreview)
          .toList();
      final suggestions = feed.isEmpty
          ? (await _api.getRecentMemberRecipes())
              .map(RecipeDisplayModel.fromPreview)
              .toList()
          : const <RecipeDisplayModel>[];
      if (_disposed) return;
      _feed = feed;
      _suggestions = suggestions;
    } on SocialException catch (e) {
      // Déjà tracée par le service.
      if (_disposed) return;
      _error = e.message;
    }
    _isLoading = false;
    _notify();
  }

  /// Ajoute aux favoris ou retire. Le cœur change tout de suite ; en cas de
  /// refus il revient à l'état d'avant et `false` est renvoyé. Sans session,
  /// rien ne change et `false` est renvoyé.
  Future<bool> toggleFavorite(RecipeDisplayModel recipe) {
    final favorites = FavoritesService();
    return favorites.setFavorite(
        recipe.id, !favorites.isFavorite(recipe.id), _api);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    SocialService.changes.removeListener(load);
    ReviewService.changes.removeListener(load);
    super.dispose();
  }
}
