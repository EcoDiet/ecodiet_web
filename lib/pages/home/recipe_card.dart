import 'package:flutter/material.dart';

import '../../widgets/app_card.dart';
import '../../widgets/carbon_badge.dart';
import '../../widgets/health_badge.dart';
import '../../services/goal_fit.dart';
import '../../services/recipe_filtering.dart' show recipeGoalFit;
import '../../widgets/season_badge.dart';
import '../recipe_infos/reviews_section.dart' show formatRating;
import '../../models/home_models.dart';
import '../../widgets/cover_network_image.dart';
import '../../widgets/profile_avatar.dart' show OfficialBadge;
import '../../utils/text_labels.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';

/// Carte recette (accueil, « Voir tout », profil) : une grande photo avec
/// ses badges (saison, durée, scores, « Pour toi »), puis le titre et une
/// ligne « @auteur · ★ note ». Les favoris s'ajoutent depuis la fiche.
///
/// Prend toute la place de sa case, dont la hauteur est fixée.
class RecipeCard extends StatelessWidget {
  const RecipeCard({super.key, required this.recipe, this.showAuthor = true});

  final RecipeDisplayModel recipe;

  /// « @pseudo » de l'auteur ; faux sur la page de cet auteur, où toutes
  /// les cartes sont de lui.
  final bool showAuthor;

  /// Pseudo de l'auteur à afficher (membre ou compte officiel), ou `null`.
  String? get _author {
    final pseudo = recipe.authorPseudo;
    return showAuthor && pseudo != null && pseudo.isNotEmpty ? pseudo : null;
  }

  String get _semanticsLabel =>
      'Recette : ${recipe.title}, ${typeDisplayLabel(recipe.category)}, ${recipe.duration}'
      '${_author != null ? ', par $_author' : ''}'
      '${recipe.inSeason ? ', de saison' : ''}'
      '${recipe.carbon != null ? ', impact carbone ${recipe.carbon!.grade.label.toLowerCase()}' : ''}'
      '${recipe.health != null ? ', score santé ${recipe.health!.grade.letter}' : ''}'
      '${recipe.rating != null ? ', notée ${formatRating(recipe.rating!)} sur 5 par ${recipe.ratingCount} membre${recipe.ratingCount > 1 ? 's' : ''}' : ''}';

  @override
  Widget build(BuildContext context) {
    void open() => Navigator.pushNamed(context, '/recipe', arguments: {
          'id': recipe.id,
          'title': recipe.title,
          'description': recipe.category,
        });
    return Semantics(
      label: _semanticsLabel,
      button: true,
      onTap: open,
      excludeSemantics: true,
      child: AppCard(
        padding: EdgeInsets.zero,
        onTap: open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // La photo prend toute la hauteur laissée par le texte, la même
            // sur toutes les cartes : le titre a toujours deux lignes de
            // place.
            Expanded(child: _photo()),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _title(),
                  const SizedBox(height: AppSpacing.xs),
                  _reserved('', AppTextStyles.label, _meta()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photo() {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Dégradé affiché si l'image échoue ou est absente.
        DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.green, AppColors.lightGreen],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Center(
            child: Icon(Icons.eco,
                size: 40, color: Colors.white.withValues(alpha: 0.6)),
          ),
        ),
        if (recipe.imageUrl != null)
          CoverNetworkImage(imageUrl: recipe.imageUrl!),
        if (recipe.inSeason)
          const Positioned(
              top: AppSpacing.s, left: AppSpacing.s, child: SeasonBadge()),
        Positioned(
          top: AppSpacing.s,
          right: AppSpacing.s,
          child: _DurationBadge(recipe.duration),
        ),
        if (recipe.carbon != null || recipe.health != null)
          Positioned(
            bottom: AppSpacing.s,
            left: AppSpacing.s,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (recipe.carbon != null) CarbonBadge(carbon: recipe.carbon!),
                if (recipe.carbon != null && recipe.health != null)
                  const SizedBox(width: AppSpacing.xs),
                if (recipe.health != null)
                  HealthBadge(nutrition: recipe.health!),
              ],
            ),
          ),
        // « Pour toi » : recette très adaptée à son objectif.
        Positioned(
          bottom: AppSpacing.s,
          right: AppSpacing.s,
          child: GoalFitPill(recipe: recipe),
        ),
      ],
    );
  }

  /// Deux lignes toujours réservées (98 % des titres tiennent en entier) :
  /// photos et « @auteur · note » restent alignés d'une carte à l'autre.
  Widget _title() {
    return _reserved(
      '\n',
      AppTextStyles.bodyStrong,
      Text(
        recipe.title,
        style: AppTextStyles.bodyStrong,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  /// [child], avec au moins la hauteur de [lines] écrit en [style].
  static Widget _reserved(String lines, TextStyle style, Widget child) {
    return Stack(
      children: [
        Visibility(
          visible: false,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: Text(lines, style: style),
        ),
        child,
      ],
    );
  }

  /// « @Ecodiet ✓ · ★ 5,0 (1) » ; vide sans auteur ni note.
  Widget _meta() {
    final author = _author;
    final rating = recipe.rating;
    return Row(
      children: [
        if (author != null) ...[
          Flexible(
            child: Text(
              '@$author',
              style: AppTextStyles.label.copyWith(color: AppColors.green),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (recipe.authorOfficial) ...[
            const SizedBox(width: 3),
            const OfficialBadge(size: 13),
          ],
        ],
        if (author != null && rating != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text('·', style: AppTextStyles.detail),
          ),
        if (rating != null) ...[
          const Icon(Icons.star_rounded, size: 14, color: AppColors.star),
          const SizedBox(width: 2),
          // Peut rétrécir aussi : rien ne déborde sur une carte étroite,
          // même avec un texte agrandi.
          Flexible(
            child: Text(
              '${formatRating(rating)} (${recipe.ratingCount})',
              style: AppTextStyles.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }
}

/// Durée posée sur la photo. Même taille que les autres badges de la photo
/// (saison, scores), partagés avec le fil et la publication.
class _DurationBadge extends StatelessWidget {
  const _DurationBadge(this.duration);

  final String duration;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: ShapeDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_outlined, size: 11, color: Colors.white),
          const SizedBox(width: 3),
          Text(
            duration,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// « Pour toi » : la recette est très adaptée à l'objectif de la personne
/// connectée. Rien sinon.
class GoalFitPill extends StatelessWidget {
  const GoalFitPill({super.key, required this.recipe});

  final RecipeDisplayModel recipe;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UserGoal?>(
      valueListenable: currentGoal,
      builder: (context, goal, _) {
        if (recipeGoalFit(recipe, goal)?.level != GoalFitLevel.good) {
          return const SizedBox.shrink();
        }
        return Tooltip(
          message: 'Très adaptée à ton objectif : ${goal!.label.toLowerCase()}',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.green,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.flag_rounded, size: 11, color: Colors.white),
                SizedBox(width: 3),
                Text('Pour toi',
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
              ],
            ),
          ),
        );
      },
    );
  }
}
