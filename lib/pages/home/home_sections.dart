import 'package:flutter/material.dart';

import '../../models/recipe_display.dart';
import '../../models/quiz.dart';
import '../../rules/taste_recommendation.dart'
    show IngredientPreference, topIngredients;
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/card_carousel.dart';
import '../../widgets/removable_chip.dart';
import '../../widgets/section_title.dart';
import 'quiz_card.dart';
import '../../widgets/recipe/recipe_card.dart';
import 'recipe_grid.dart';

/// « Juste pour toi » : une ligne qui défile sur téléphone ([compact]), une
/// grille sinon.
class RecommendedSection extends StatelessWidget {
  const RecommendedSection({
    super.key,
    required this.recipes,
    required this.preferences,
    required this.sideMargin,
    required this.compact,
    required this.onViewAll,
    this.onRefine,
  });

  final List<RecipeDisplayModel> recipes;

  /// Ingrédients préférés, d'après le swipe de goûts.
  final List<IngredientPreference> preferences;
  final double sideMargin;
  final bool compact;
  final VoidCallback onViewAll;

  /// « Affiner » : refaire le swipe. `null` tant qu'il n'a pas été fait.
  final VoidCallback? onRefine;

  @override
  Widget build(BuildContext context) {
    final margin = EdgeInsets.symmetric(horizontal: sideMargin);
    // « Lentilles 67 % · Lait de coco 50 % ».
    final tastes = topIngredients(preferences, count: 3)
        .map((p) => '${p.label} ${p.percent} %')
        .join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: margin,
          child: SectionTitle(
            'Juste pour toi',
            action: Row(
              children: [
                if (onRefine != null)
                  AppButton.quiet(
                      label: 'Affiner',
                      icon: Icons.swipe_rounded,
                      onPressed: onRefine),
                AppButton.quiet(label: 'Voir tout', onPressed: onViewAll),
              ],
            ),
          ),
        ),
        if (tastes.isNotEmpty)
          Padding(
            padding: margin,
            child: Text(
              'Selon tes goûts : $tastes',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.detail,
            ),
          ),
        const SizedBox(height: AppSpacing.m),
        if (compact)
          CardCarousel(
            height: 220,
            cardWidth: 200,
            sideMargin: sideMargin,
            itemCount: recipes.length,
            itemBuilder: (_, i) =>
                RecipeCard(key: ValueKey(recipes[i].id), recipe: recipes[i]),
          )
        else
          RecipeGrid(recipes: recipes, padding: margin, insideScroll: true),
      ],
    );
  }
}

/// « Nos recettes » : le tri en cours, une page de recettes, et de quoi en
/// changer.
class RecipesSection extends StatelessWidget {
  const RecipesSection({
    super.key,
    required this.recipes,
    required this.total,
    required this.page,
    required this.pageCount,
    this.sortLabel,
    required this.onClearSort,
    this.onPrevious,
    this.onNext,
  });

  final List<RecipeDisplayModel> recipes;
  final int total;

  /// Page affichée, à partir de 1.
  final int page;
  final int pageCount;

  /// Tri en cours, ou `null` pour la pertinence.
  final String? sortLabel;
  final VoidCallback onClearSort;

  /// `null` sur la première et la dernière page.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          'Nos recettes ($total)',
          action: switch (sortLabel) {
            null => null,
            final label => RemovableChip(
                label: label,
                semanticsLabel:
                    'Trié par $label. Revenir au tri par pertinence',
                onRemove: onClearSort,
              ),
          },
        ),
        const SizedBox(height: AppSpacing.m),
        RecipeGrid(recipes: recipes, insideScroll: true),
        const SizedBox(height: AppSpacing.l),
        // Réduite au besoin pour tenir sur les écrans étroits.
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                AppButton.secondary(
                    label: 'Précédent',
                    icon: Icons.chevron_left_rounded,
                    onPressed: onPrevious),
                const SizedBox(width: AppSpacing.m),
                Text('Page $page / $pageCount',
                    style: AppTextStyles.bodyStrong),
                const SizedBox(width: AppSpacing.m),
                AppButton.secondary(
                    label: 'Suivant',
                    icon: Icons.chevron_right_rounded,
                    onPressed: onNext),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// « Teste tes connaissances » : les quiz, côte à côte s'il y a la place.
class QuizSection extends StatelessWidget {
  const QuizSection({super.key, required this.quizzes});

  final List<QuizPreview> quizzes;

  static const double _cardWidth = 360;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Teste tes connaissances'),
        const SizedBox(height: AppSpacing.m),
        LayoutBuilder(
          builder: (context, constraints) {
            final full = constraints.maxWidth < 2 * _cardWidth;
            return Wrap(
              spacing: AppSpacing.m,
              runSpacing: AppSpacing.m,
              children: [
                for (final quiz in quizzes)
                  SizedBox(
                    key: ValueKey(quiz.id),
                    width: full ? constraints.maxWidth : _cardWidth,
                    child: QuizCard(quiz: quiz),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
