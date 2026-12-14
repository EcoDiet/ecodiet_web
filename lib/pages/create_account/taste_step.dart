import 'package:flutter/material.dart';

import '../../models/recipe_display.dart';
import '../../rules/taste_logic.dart';
import '../../rules/taste_recommendation.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_empty_state.dart';
import '../taste/taste_summary.dart';
import '../taste/taste_swipe_deck.dart';

/// Étape 6 : cartes à swiper, puis résumé des goûts et fin de l'inscription.
class TasteStep extends StatelessWidget {
  /// `null` pendant le chargement.
  final List<RecipeDisplayModel>? deck;

  /// `null` tant que toutes les cartes ne sont pas swipées.
  final List<SwipeVote>? votes;
  final String? error;

  /// Change à chaque nouvelle pile, pour repartir de la première carte.
  final int generation;
  final VoidCallback onRetry;
  final ValueChanged<List<SwipeVote>> onSwiped;
  final VoidCallback onRestart;

  /// Termine l'inscription ; `null` pendant l'envoi.
  final VoidCallback? onRegister;

  const TasteStep({
    super.key,
    required this.deck,
    required this.votes,
    required this.error,
    required this.generation,
    required this.onRetry,
    required this.onSwiped,
    required this.onRestart,
    required this.onRegister,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.l, vertical: AppSpacing.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            votes == null
                ? 'Glisse à droite si ça te tente, à gauche sinon. '
                    'Le cœur met la recette de côté dans tes favoris. '
                    'Touche une carte pour voir la recette en détail.'
                : 'Merci ! Tes suggestions tiendront compte de tes goûts.',
            style: AppTextStyles.detail,
          ),
          const SizedBox(height: AppSpacing.m),
          Expanded(child: _body()),
          if (votes == null)
            Center(
              child: AppButton.quiet(
                  label: 'Passer et terminer l\'inscription',
                  onPressed: onRegister),
            ),
        ],
      ),
    );
  }

  Widget _body() {
    final deck = this.deck;
    final votes = this.votes;
    if (error case final error?) {
      return Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          child: AppEmptyState(
              // Lu sans erreur : il n'y a rien à proposer.
              icon: deck == null
                  ? Icons.cloud_off_rounded
                  : Icons.restaurant_menu_rounded,
              title: error,
              onRetry: onRetry),
        ),
      );
    }
    if (deck == null) {
      return Center(
        child: Semantics(
          label: 'Chargement des recettes',
          child: const CircularProgressIndicator(),
        ),
      );
    }
    if (votes == null) {
      return TasteSwipeDeck(
        key: ValueKey('onboarding-swipe-$generation'),
        deck: deck,
        onFinished: onSwiped,
      );
    }
    return SingleChildScrollView(
      child: TasteSummary(
        profile: buildTasteProfile(deck, votes),
        ingredients: topIngredients(
            ingredientPreferences(votes, {for (final r in deck) r.id: r})),
        note: superLikeNote(
          votes.where((v) => v.verdict == SwipeVerdict.superLike).length,
          pending: true,
        ),
        primaryLabel: 'Terminer l\'inscription',
        onPrimary: onRegister,
        onRestart: onRestart,
      ),
    );
  }
}
