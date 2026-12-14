import 'package:flutter/material.dart';

import '../../models/recipe_display.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/responsive.dart';
import '../../utils/text_labels.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_empty_state.dart';
import '../../widgets/recipe/open_recipe.dart';
import '../../widgets/recipe/recipe_photo.dart';
import 'folder_controller.dart' show recipeCountLong;

/// Haut de la page, toujours visible : retour, nom du dossier et nombre de
/// recettes.
class FolderHeader extends StatelessWidget {
  const FolderHeader({
    super.key,
    required this.label,
    required this.color,
    required this.isFavorites,
    required this.recipeCount,
    this.onBack,
  });

  final String label;
  final Color color;
  final bool isFavorites;

  /// `null` : pas encore connu.
  final int? recipeCount;

  /// `null` sur l'onglet « Favoris », qui n'a rien derrière lui.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (onBack case final onBack?) ...[
          if (isDesktop(context))
            AppButton.quiet(
                label: 'Retour',
                icon: Icons.arrow_back_rounded,
                onPressed: onBack)
          else
            AppIconButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Retour',
                color: AppColors.green,
                onPressed: onBack),
          const SizedBox(width: AppSpacing.s),
        ],
        Icon(isFavorites ? Icons.favorite_rounded : Icons.folder_rounded,
            size: AppSizes.largeIcon, color: color),
        const SizedBox(width: AppSpacing.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: onBack == null
                      ? AppTextStyles.pageTitle
                      : AppTextStyles.largeTitle,
                ),
              ),
              Text(
                switch (recipeCount) {
                  final count? => recipeCountLong(count),
                  null => '',
                },
                style: AppTextStyles.detail,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Recette d'un dossier : petite photo, titre, durée et type de plat.
class FolderRecipeCard extends StatelessWidget {
  const FolderRecipeCard({super.key, required this.recipe, this.onRemove});

  final RecipeDisplayModel recipe;

  /// Bouton « Retirer de la liste ». `null` sur téléphone, où l'on balaye la
  /// carte : une flèche prend sa place.
  final VoidCallback? onRemove;

  static const double _photoWidth = 104;

  /// Même hauteur pour toutes les cartes : deux lignes de titre et une de
  /// détail, à la taille de texte choisie par la personne.
  static double height(BuildContext context) {
    double line(TextStyle style) =>
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return 2 * line(AppTextStyles.bodyStrong) +
        line(AppTextStyles.detail) +
        AppSpacing.xs +
        2 * AppSpacing.l;
  }

  /// « 1h 15min · Plat principal », sans ce qui est inconnu.
  String get _details => [
        recipe.duration,
        typeDisplayLabel(recipe.category),
      ].where((detail) => detail.isNotEmpty).join(' · ');

  @override
  Widget build(BuildContext context) {
    void open() => openRecipe(context, recipe);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              label: 'Recette : ${recipe.title}'
                  '${_details.isEmpty ? '' : ', $_details'}',
              button: true,
              onTap: open,
              excludeSemantics: true,
              child: InkWell(
                onTap: open,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: _photoWidth,
                      child:
                          RecipePhoto(imageUrl: recipe.imageUrl, leafSize: 32),
                    ),
                    const SizedBox(width: AppSpacing.l),
                    Expanded(child: _texts()),
                    if (onRemove == null) ...[
                      const SizedBox(width: AppSpacing.s),
                      const Icon(Icons.chevron_right,
                          size: AppSizes.icon, color: AppColors.muted),
                    ],
                    const SizedBox(width: AppSpacing.m),
                  ],
                ),
              ),
            ),
          ),
          if (onRemove case final onRemove?)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.s),
              child: AppIconButton(
                icon: Icons.remove_circle_outline,
                tooltip: 'Retirer de la liste',
                color: AppColors.error,
                onPressed: onRemove,
              ),
            ),
        ],
      ),
    );
  }

  Widget _texts() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(recipe.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodyStrong),
        if (_details.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(_details,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.detail),
        ],
      ],
    );
  }
}

/// Téléphone : balayer la carte vers la gauche retire la recette.
class DismissibleFolderCard extends StatelessWidget {
  const DismissibleFolderCard(
      {super.key, required this.recipe, required this.onRemove});

  final RecipeDisplayModel recipe;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key(recipe.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.xl),
        decoration: const BoxDecoration(
          color: AppColors.error,
          borderRadius: AppRadius.card,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.delete_rounded,
                size: AppSizes.icon, color: Colors.white),
            const SizedBox(height: AppSpacing.xs),
            Text('Retirer',
                style: AppTextStyles.label.copyWith(color: Colors.white)),
          ],
        ),
      ),
      onDismissed: (_) => onRemove(),
      child: FolderRecipeCard(recipe: recipe),
    );
  }
}

/// Aucune recette : comment en ajouter.
class FolderEmptyState extends StatelessWidget {
  const FolderEmptyState({super.key, required this.isFavorites});

  final bool isFavorites;

  @override
  Widget build(BuildContext context) {
    return isFavorites
        ? const AppEmptyState(
            icon: Icons.favorite_rounded,
            title: 'Aucun favori pour l\'instant',
            message: 'Appuie sur ♡ dans une recette pour l\'ajouter ici',
          )
        : const AppEmptyState(
            icon: Icons.folder_rounded,
            title: 'Dossier vide',
            message: 'Ajoute des recettes depuis la page d\'une recette',
          );
  }
}
