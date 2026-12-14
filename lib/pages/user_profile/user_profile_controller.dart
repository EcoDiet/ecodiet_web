import 'package:flutter/foundation.dart';

import '../../models/public_profile.dart';
import '../../models/recipe.dart' show RecipePreview;
import '../../models/recipe_display.dart';
import '../../services/ecodiet_api.dart';
import '../../services/social_service.dart';
import '../../utils/app_log.dart';

/// Profil public d'un membre : ses recettes et l'abonnement de la personne
/// connectée. Se recharge après un changement de profil ou d'abonnement.
/// L'API est injectable pour les tests.
class UserProfileController extends ChangeNotifier {
  UserProfileController({required this.userId, EcoDietApi? api})
      : _api = api ?? EcoDietApi() {
    SocialService.changes.addListener(load);
  }

  /// Identifiant du membre, ou `null` si l'adresse de la page n'en donne pas.
  final String? userId;
  final EcoDietApi _api;
  bool _disposed = false;

  PublicProfile? _profile;
  List<RecipeDisplayModel> _recipes = const [];
  bool _isFollowing = false;
  bool _isLoading = true;
  bool _isBusy = false;
  String? _error;

  /// `null` tant qu'il n'est pas lu, ou si le membre n'en a pas.
  PublicProfile? get profile => _profile;

  /// Recettes du membre, prêtes pour les cartes de l'accueil (scores calculés
  /// une fois au chargement).
  List<RecipeDisplayModel> get recipes => _recipes;

  bool get isFollowing => _isFollowing;

  /// Vrai jusqu'à la première réponse ; un rechargement n'affiche pas d'attente.
  bool get isLoading => _isLoading;

  /// Vrai pendant l'envoi d'un abonnement ou d'un désabonnement.
  bool get isBusy => _isBusy;

  /// Message prêt à afficher, ou `null`. Après un rechargement raté, [profile]
  /// reste présent : la page continue de l'afficher et ne montre pas ce message.
  String? get error => _error;

  /// La personne connectée regarde son propre profil. Relu à chaque appel,
  /// jamais gardé : la session peut changer pendant que la page est affichée.
  bool get isMe => userId != null && userId == _api.supabaseUserId;

  Future<void> load() async {
    final social = _api.social;
    final id = userId;
    if (social == null || id == null) {
      _isLoading = false;
      _error = social == null
          ? 'Connecte-toi pour voir les profils.'
          : 'Profil introuvable.';
      _notify();
      return;
    }
    try {
      final results = await Future.wait([
        social.profileById(id),
        _api.getRecipesByAuthor(id),
        if (!isMe) social.isFollowing(id),
      ]);
      if (_disposed) return;
      _profile = results[0] as PublicProfile?;
      // Le cœur des cartes lit FavoritesService : pas besoin des favoris.
      _recipes = (results[1] as List<RecipePreview>)
          .map(RecipeDisplayModel.fromPreview)
          .toList();
      _isFollowing = !isMe && results[2] as bool;
      _error = _profile == null
          ? "Ce membre n'a pas encore de profil public."
          : null;
    } on SocialException catch (e) {
      // Déjà tracée par le service.
      if (_disposed) return;
      _error = e.message;
    } catch (error, stack) {
      appLog.w('Erreur chargement profil public',
          error: error, stackTrace: stack);
      if (_disposed) return;
      _error = 'Profil indisponible : vérifie ta connexion.';
    }
    _isLoading = false;
    _notify();
  }

  /// S'abonne ou se désabonne. Renvoie le message d'un refus, sinon `null`.
  ///
  /// Pour s'abonner il faut un pseudo public : [ensureProfile] reçoit le
  /// pseudo du membre, demande le sien à la personne et renvoie `false` si
  /// elle annule ; rien n'est alors envoyé. Le bouton et les compteurs changent
  /// au rechargement qui suit [SocialService.changes], pas avant.
  Future<String?> toggleFollow(
      {required Future<bool> Function(String pseudo) ensureProfile}) async {
    final social = _api.social;
    final profile = _profile;
    if (social == null || profile == null) return null;
    if (!_isFollowing && !await ensureProfile(profile.pseudo)) return null;
    // Page fermée pendant la saisie du pseudo.
    if (_disposed) return null;
    _isBusy = true;
    _notify();
    try {
      if (_isFollowing) {
        await social.unfollow(profile.userId);
      } else {
        await social.follow(profile.userId);
      }
      return null;
    } on SocialException catch (e) {
      return e.message;
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  /// De quoi lire la liste des abonnés ou des abonnements, ou `null` sans
  /// compte ou sans profil. Une liste déjà ouverte reste lisible si la session
  /// se ferme.
  Future<List<PublicProfile>> Function()? listReader(
      {required bool followers}) {
    final social = _api.social;
    final profile = _profile;
    if (social == null || profile == null) return null;
    return followers
        ? () => social.followers(profile.userId)
        : () => social.following(profile.userId);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    SocialService.changes.removeListener(load);
    super.dispose();
  }
}
