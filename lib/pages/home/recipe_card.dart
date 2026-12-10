import 'package:flutter/material.dart';

import '../../utils/responsive.dart';
import '../../widgets/favorite_button.dart';
import '../../widgets/carbon_badge.dart';
import '../../widgets/health_badge.dart';
import '../../services/goal_fit.dart';
import 'recipe_filtering.dart' show recipeGoalFit;
import '../../widgets/season_badge.dart';
import '../recipe_infos/reviews_section.dart' show formatRating;
import '../taste/taste_logic.dart' show recipeIngredientSummary;
import 'home_models.dart';
import '../../widgets/cover_network_image.dart';
import '../../utils/text_labels.dart';

/// Carte recette de l'accueil (image, durée, titre, bouton favori).
class RecipeCard extends StatelessWidget {
  final RecipeDisplayModel recipe;
  final VoidCallback onToggleFavorite;

  /// Raison de la recommandation (« Lentilles, Lait de coco ») : remplace la
  /// ligne d'ingrédients dans « Juste pour vous ».
  final String? reason;

  /// Prend toute la largeur de sa case (grilles) au lieu de 200 px sur
  /// téléphone (listes horizontales).
  final bool fillWidth;

  /// « @pseudo » de l'auteur dans le sous-titre ; faux sur la page de cet
  /// auteur, où toutes les cartes sont de lui.
  final bool showAuthor;

  const RecipeCard({
    super.key,
    required this.recipe,
    required this.onToggleFavorite,
    this.reason,
    this.fillWidth = false,
    this.showAuthor = true,
  });

  /// « Plat principal · @lea », précédé de « · » quand la note est affichée.
  /// Le pseudo du compte officiel n'est pas répété sur chaque carte du
  /// catalogue : il figure sur la fiche.
  String _subtitle() {
    final parts = [
      typeDisplayLabel(recipe.category),
      if (showAuthor && recipe.authorPseudo != null && recipe.byMember)
        '@${recipe.authorPseudo}',
    ].where((part) => part.isNotEmpty).join(' · ');
    if (parts.isEmpty) return '';
    return recipe.rating != null ? ' · $parts' : parts;
  }

  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop(context);
    return Semantics(
      label:
          'Recette : ${recipe.title}, ${typeDisplayLabel(recipe.category)}, ${recipe.duration}'
          '${recipe.inSeason ? ', de saison' : ''}'
          '${recipe.carbon != null ? ', impact carbone ${recipe.carbon!.grade.label.toLowerCase()}' : ''}'
          '${recipe.health != null ? ', score santé ${recipe.health!.grade.letter}' : ''}'
          '${recipe.rating != null ? ', notée ${formatRating(recipe.rating!)} sur 5 par ${recipe.ratingCount} membre${recipe.ratingCount > 1 ? 's' : ''}' : ''}',
      button: true,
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(12)),
                child: SizedBox(
                  height: 110,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Gradient de fond affiché si l'image échoue ou est absente
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF2F6B3F), Color(0xFF63A96E)],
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
                              if (recipe.carbon != null &&
                                  recipe.health != null)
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
                ),
              ),
              // Contenu
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            recipe.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1F2E1F),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              if (recipe.rating != null) ...[
                                const Icon(Icons.star_rounded,
                                    size: 14, color: Color(0xFFE0A526)),
                                const SizedBox(width: 2),
                                Text(
                                  '${formatRating(recipe.rating!)} '
                                  '(${recipe.ratingCount})',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1F2E1F),
                                  ),
                                ),
                              ],
                              Expanded(
                                child: Text(
                                  _subtitle(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF2F6B3F),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          if (reason != null)
                            Row(
                              children: [
                                const Icon(Icons.favorite_rounded,
                                    size: 11, color: Color(0xFFD9692A)),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    reason!,
                                    semanticsLabel:
                                        'Recommandée pour : ${reason!}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF8A4A15),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            )
                          else
                            Text(
                              recipeIngredientSummary(recipe),
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[700],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    FavoriteButton(
                      recipeId: recipe.id,
                      onToggle: onToggleFavorite,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
              color: const Color(0xFF2F6B3F),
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
