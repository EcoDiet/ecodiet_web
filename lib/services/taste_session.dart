import '../models/recipe_display.dart';
import '../models/taste_profile.dart';
import 'ecodiet_api.dart';
import 'favorites_service.dart';
import '../rules/taste_logic.dart';

/// Cartes à swiper et catalogue complet (pour relire les recettes votées).
class SwipeSession {
  final List<RecipeDisplayModel> deck;
  final List<RecipeDisplayModel> catalog;
  const SwipeSession(this.deck, this.catalog);
}

/// Charge les recettes et choisit les cartes selon les contraintes. Les
/// recettes déjà swipées (`alreadySwiped`) ne reviennent pas, pour que
/// « Affiner » apporte de nouvelles informations.
Future<SwipeSession> loadSwipeSession(
  EcoDietApi api,
  SwipeConstraints constraints, {
  Set<String> alreadySwiped = const {},
}) async {
  final previews = await api.getAllRecipePreviews();
  final catalog =
      previews.map((p) => RecipeDisplayModel.fromPreview(p)).toList();
  var deck = selectSwipeDeck(
    catalog.where((r) => !alreadySwiped.contains(r.id)).toList(),
    constraints: constraints,
  );
  // Presque tout a déjà été swipé : on repropose aussi les anciennes.
  if (deck.length < kSwipeDeckSize ~/ 2) {
    deck = selectSwipeDeck(catalog, constraints: constraints);
  }
  return SwipeSession(deck, catalog);
}

/// Construit le profil à partir des votes de la session, ajoutés à
/// l'historique (`previous`), et l'enregistre (appareil + serveur).
/// Connecté, les coups de cœur rejoignent les favoris tout de suite ; à
/// l'inscription (`email` fourni), ils restent en attente jusqu'à la
/// première connexion.
Future<TasteProfile> saveSwipeResult(
  EcoDietApi api,
  List<RecipeDisplayModel> catalog,
  List<SwipeVote> votes, {
  TasteProfile? previous,
  String? email,
  String? userId,
  String source = 'swipe',
}) async {
  final session = buildTasteProfile(catalog, votes);
  final allVotes = mergeVotes(previous?.votes ?? const [], session.votes);
  final full = buildTasteProfile(catalog, allVotes);
  var toSave = full.copyWith(
    votes: allVotes,
    pendingFavoriteIds: {
      ...?previous?.pendingFavoriteIds,
      ...session.pendingFavoriteIds,
    },
  );
  if (api.isLoggedIn && email == null) {
    final known = {for (final r in catalog) r.id};
    // Refusés par le serveur : gardés en attente, réessayés plus tard.
    final failed = await FavoritesService()
        .addFavorites(session.pendingFavoriteIds.where(known.contains), api);
    toSave = toSave.copyWith(pendingFavoriteIds: failed);
  }
  return api.saveTasteProfile(toSave,
      email: email, userId: userId, source: source);
}
