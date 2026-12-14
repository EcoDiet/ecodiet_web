import 'package:flutter/material.dart';

import '../../models/recipe_display.dart';
import '../../rules/recipe_filtering.dart';
import '../../rules/recipe_text.dart';
import '../../rules/taste_logic.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_pill.dart';
import '../../widgets/recipe/duration_badge.dart';
import '../../widgets/recipe/recipe_photo.dart';

/// Carte recette du swipe : grande photo, durée, titre, type, régime et
/// ingrédients principaux. `likeOpacity`, `nopeOpacity` et `loveOpacity`
/// pilotent les tampons affichés pendant le glissement.
class SwipeRecipeCard extends StatelessWidget {
  const SwipeRecipeCard({
    super.key,
    required this.recipe,
    this.likeOpacity = 0,
    this.nopeOpacity = 0,
    this.loveOpacity = 0,
    this.onShowDetails,
  });

  final RecipeDisplayModel recipe;
  final double likeOpacity;
  final double nopeOpacity;
  final double loveOpacity;

  /// Ouvre la fiche détaillée (bouton « Voir la recette »). `null` : bouton
  /// masqué (carte suivante, en arrière-plan).
  final VoidCallback? onShowDetails;

  /// Hauteur de photo qu'il faut pour y poser la durée et le bouton.
  static const double _roomyPhoto = 120;

  /// Place des textes sous la photo, au plus : deux lignes de titre, deux de
  /// pastilles et une d'ingrédients, à la taille choisie par la personne.
  static double _textsHeight(BuildContext context) {
    double line(TextStyle style) =>
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return 2 * line(AppTextStyles.sectionTitle) +
        2 * (line(AppTextStyles.label) + AppSpacing.s) +
        line(AppTextStyles.detail) +
        3 * AppSpacing.s +
        2 * AppSpacing.l;
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final roomy =
              constraints.maxHeight - _textsHeight(context) >= _roomyPhoto;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _photo(withButton: roomy)),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.l),
                child: _texts(withButton: !roomy),
              ),
            ],
          );
        },
      ),
    );
  }

  /// [withButton] : « Voir la recette » posé dessus.
  Widget _photo({required bool withButton}) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RecipePhoto(imageUrl: recipe.imageUrl, leafSize: 64),
        if (recipe.duration.isNotEmpty)
          Positioned(
            top: AppSpacing.m,
            right: AppSpacing.m,
            child: DurationBadge(recipe.duration),
          ),
        if (onShowDetails case final onShowDetails? when withButton)
          Positioned(
            bottom: AppSpacing.m,
            right: AppSpacing.m,
            child: AppButton.onDark(
                label: 'Voir la recette',
                icon: Icons.info_outline_rounded,
                onPressed: onShowDetails),
          ),
        Positioned(
          top: AppSpacing.xl,
          left: AppSpacing.l,
          child: _Stamp(
            label: 'MIAM',
            color: AppColors.green,
            angle: -0.22,
            opacity: likeOpacity,
          ),
        ),
        Positioned(
          top: AppSpacing.xl,
          right: AppSpacing.l,
          child: _Stamp(
            label: 'BOF',
            color: AppColors.nope,
            angle: 0.22,
            opacity: nopeOpacity,
          ),
        ),
        Positioned(
          bottom: AppSpacing.xl,
          left: 0,
          right: 0,
          child: Center(
            child: _Stamp(
              label: 'COUP DE CŒUR',
              color: AppColors.heart,
              angle: -0.08,
              opacity: loveOpacity,
            ),
          ),
        ),
      ],
    );
  }

  /// [withButton] : la photo est trop basse, le bouton est à côté du titre,
  /// réduit à son icône.
  Widget _texts({required bool withButton}) {
    // Libellé accentué (« entree » → « Entrée »), comme dans la fiche.
    final category = recipeTagList([recipe.category]).join();
    final ingredients = tasteIngredients(recipe).values.take(3).join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(recipe.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.sectionTitle),
            ),
            if (onShowDetails case final onShowDetails? when withButton)
              AppIconButton(
                  icon: Icons.info_outline_rounded,
                  tooltip: 'Voir la recette',
                  color: AppColors.green,
                  onPressed: onShowDetails),
          ],
        ),
        const SizedBox(height: AppSpacing.s),
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.s,
          children: [
            if (category.isNotEmpty && category != 'Recette')
              AppPill(label: category),
            AppPill.orange(
                label: tasteFeatureLabel(
                    'regime:${recipeDietLevel(recipe).name}')),
          ],
        ),
        if (ingredients.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s),
          Text(ingredients,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.detail),
        ],
      ],
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({
    required this.label,
    required this.color,
    required this.angle,
    required this.opacity,
  });

  final String label;
  final Color color;
  final double angle;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    if (opacity <= 0) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Transform.rotate(
          angle: angle,
          child: Container(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.m, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: color, width: 3),
              borderRadius: AppRadius.field,
            ),
            child: Text(label,
                style: AppTextStyles.largeTitle.copyWith(color: color)),
          ),
        ),
      ),
    );
  }
}
