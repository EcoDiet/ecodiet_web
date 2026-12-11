import 'package:flutter/material.dart';

import '../../utils/responsive.dart';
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

/// Carte recette (accueil, « Voir tout », profil) : une grande photo avec
/// ses badges (saison, durée, scores, « Pour toi »), puis le titre et une
/// ligne « @auteur · ★ note ». Les favoris s'ajoutent depuis la fiche.
class RecipeCard extends StatelessWidget {
  final RecipeDisplayModel recipe;

  /// Prend toute la largeur de sa case (grilles) au lieu de 200 px sur
  /// téléphone (listes horizontales).
  final bool fillWidth;

  /// « @pseudo » de l'auteur ; faux sur la page de cet auteur, où toutes
  /// les cartes sont de lui.
  final bool showAuthor;

  const RecipeCard({
    super.key,
    required this.recipe,
    this.fillWidth = false,
    this.showAuthor = true,
  });

  static const _titleStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.bold,
    height: 1.25,
    color: AppColors.text,
  );

  /// Pseudo de l'auteur à afficher (membre ou compte officiel), ou `null`.
  String? get _author {
    final pseudo = recipe.authorPseudo;
    return showAuthor && pseudo != null && pseudo.isNotEmpty ? pseudo : null;
  }

  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop(context);
    final meta = _meta();
    return Semantics(
      label:
          'Recette : ${recipe.title}, ${typeDisplayLabel(recipe.category)}, ${recipe.duration}'
          '${_author != null ? ', par $_author' : ''}'
          '${recipe.inSeason ? ', de saison' : ''}'
          '${recipe.carbon != null ? ', impact carbone ${recipe.carbon!.grade.label.toLowerCase()}' : ''}'
          '${recipe.health != null ? ', score santé ${recipe.health!.grade.letter}' : ''}'
          '${recipe.rating != null ? ', notée ${formatRating(recipe.rating!)} sur 5 par ${recipe.ratingCount} membre${recipe.ratingCount > 1 ? 's' : ''}' : ''}',
      button: true,
      excludeSemantics: true,
      child: InkWell(
        onTap: () => Navigator.pushNamed(
          context,
          '/recipe',
          arguments: {
            'id': recipe.id,
            'title': recipe.title,
            'description': recipe.category,
            'duration': recipe.duration,
          },
        ),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: desktop || fillWidth ? null : 200,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final photo = ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(12)),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Gradient de fond affiché si l'image échoue ou est absente
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.green, AppColors.lightGreen],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Center(
                        child: Icon(Icons.eco,
                            size: 40,
                            color: Colors.white.withValues(alpha: 0.6)),
                      ),
                    ),
                    if (recipe.imageUrl != null)
                      CoverNetworkImage(imageUrl: recipe.imageUrl!),
                    if (recipe.inSeason)
                      const Positioned(
                        top: 8,
                        left: 8,
                        child: SeasonBadge(),
                      ),
                    if (recipe.carbon != null || recipe.health != null)
                      Positioned(
                        bottom: 8,
                        left: 8,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (recipe.carbon != null)
                              CarbonBadge(carbon: recipe.carbon!),
                            if (recipe.carbon != null && recipe.health != null)
                              const SizedBox(width: 4),
                            if (recipe.health != null)
                              HealthBadge(nutrition: recipe.health!),
                          ],
                        ),
                      ),
                    // « Pour toi » : recette très adaptée à son objectif.
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: GoalFitPill(recipe: recipe),
                    ),
                    // Badge durée
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.timer_outlined,
                                size: 11, color: Colors.white),
                            const SizedBox(width: 3),
                            Text(
                              recipe.duration,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // La photo prend toute la hauteur laissée par le texte,
                  // la même sur toutes les cartes : le titre a toujours
                  // deux lignes de place.
                  if (constraints.hasBoundedHeight)
                    Expanded(child: photo)
                  else
                    SizedBox(height: 150, child: photo),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Deux lignes toujours réservées (98 % des titres
                        // tiennent en entier) : photos et « @auteur · note »
                        // restent alignés d'une carte à l'autre.
                        Stack(
                          children: [
                            const ExcludeSemantics(
                              child: Visibility(
                                visible: false,
                                maintainSize: true,
                                maintainAnimation: true,
                                maintainState: true,
                                child: Text('\n', style: _titleStyle),
                              ),
                            ),
                            Text(
                              recipe.title,
                              style: _titleStyle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                        if (meta != null) ...[
                          const SizedBox(height: 4),
                          meta,
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// « @Ecodiet ✓ · ★ 5,0 (1) », ou `null` sans auteur ni note.
  Widget? _meta() {
    final author = _author;
    final rating = recipe.rating;
    if (author == null && rating == null) return null;
    return Row(
      children: [
        if (author != null) ...[
          Flexible(
            child: Text(
              '@$author',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.green,
              ),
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
            child: Text('·',
                style: TextStyle(fontSize: 12, color: Colors.grey[600])),
          ),
        if (rating != null) ...[
          const Icon(Icons.star_rounded, size: 14, color: Color(0xFFE0A526)),
          const SizedBox(width: 2),
          // Peut rétrécir aussi : rien ne déborde sur une carte étroite,
          // même avec un texte agrandi.
          Flexible(
            child: Text(
              '${formatRating(rating)} (${recipe.ratingCount})',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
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
