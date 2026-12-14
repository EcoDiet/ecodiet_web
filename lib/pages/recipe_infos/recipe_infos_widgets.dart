import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/recipe_image.dart';
import '../../widgets/account/profile_avatar.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_pill.dart';
import '../../widgets/recipe/recipe_lists.dart';
import '../../widgets/recipe/recipe_photo.dart';
import 'recipe_content.dart';

/// Haut de la fiche sur téléphone : la photo, puis une barre verte une fois
/// la page défilée. Retour et favori restent à portée.
class RecipePhotoBar extends StatelessWidget {
  const RecipePhotoBar({
    super.key,
    required this.title,
    required this.photo,
    required this.isFavorite,
    required this.onBack,
    required this.onToggleFavorite,
  });

  final String title;
  final String photo;
  final bool isFavorite;
  final VoidCallback onBack;
  final VoidCallback onToggleFavorite;

  static const double _photoHeight = 260;

  /// Place du retour et du favori, de chaque côté du titre.
  static const double _titleMargin = AppSizes.touchTarget + AppSpacing.l;

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      expandedHeight: _photoHeight,
      pinned: true,
      elevation: 0,
      backgroundColor: AppColors.darkGreen,
      leading: Center(
        child: AppIconButton(
          icon: Icons.arrow_back_ios_new_rounded,
          tooltip: 'Retour',
          color: AppColors.text,
          background: Colors.white,
          onPressed: onBack,
        ),
      ),
      leadingWidth: _titleMargin,
      actions: [
        AppIconButton(
          icon: isFavorite
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          tooltip: favoriteLabel(isFavorite: isFavorite),
          color: isFavorite ? AppColors.heart : AppColors.text,
          background: Colors.white,
          onPressed: onToggleFavorite,
        ),
        const SizedBox(width: AppSpacing.s),
      ],
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: true,
        titlePadding: const EdgeInsets.fromLTRB(
            _titleMargin, 0, _titleMargin, AppSpacing.l),
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.bodyStrong.copyWith(color: Colors.white),
        ),
        background: Stack(
          fit: StackFit.expand,
          children: [
            RecipePhoto(imageUrl: recipeImageUrl(photo), leafSize: 72),
            // Voile sous le titre, lisible sur toutes les photos.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.center,
                  colors: [
                    AppColors.darkGreen.withValues(alpha: 0.8),
                    AppColors.darkGreen.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Titre, auteur, type de plat ; sans type, le texte [noCategory] s'il y en
/// a un.
class RecipeHeading extends StatelessWidget {
  const RecipeHeading(this.content, {super.key, this.noCategory});

  final RecipeContent content;
  final String? noCategory;

  @override
  Widget build(BuildContext context) {
    final details = content.details;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.s,
      children: [
        Semantics(
          header: true,
          child: Text(content.title, style: AppTextStyles.pageTitle),
        ),
        if (details.authorId case final authorId?)
          AuthorLink(
            userId: authorId,
            pseudo: details.authorPseudo,
            photo: details.authorPhoto,
            official: details.authorOfficial,
          ),
        if (content.category case final category?)
          AppPill(label: category)
        else if (noCategory case final text?)
          Text(text, style: AppTextStyles.detail),
      ],
    );
  }
}

/// Temps et difficulté, côte à côte.
class RecipeStats extends StatelessWidget {
  const RecipeStats(this.content, {super.key});

  final RecipeContent content;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: RecipeFacts([
        (Icons.access_time_rounded, 'Temps', content.duration),
        (Icons.signal_cellular_alt_rounded, 'Difficulté', content.difficulty),
      ]),
    );
  }
}

/// Allergènes, type de plat, régime et occasion. [wrap] : à la ligne (colonne
/// de l'ordinateur) au lieu de défiler de côté (téléphone).
class RecipeTags extends StatelessWidget {
  const RecipeTags(this.content, {super.key, this.wrap = false});

  final RecipeContent content;
  final bool wrap;

  /// Faux si la recette n'en a aucun : la ligne n'a pas lieu d'être.
  static bool hasAny(RecipeContent content) =>
      content.allergens.isNotEmpty ||
      [content.dishType, content.diet, content.occasion]
          .any((tag) => tag.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final tags = [
      for (final allergen in content.allergens)
        AppPill.red(
            icon: Icons.warning_amber_rounded, label: 'Allergène: $allergen'),
      if (content.dishType.isNotEmpty)
        AppPill.neutral(
            icon: Icons.restaurant_rounded, label: 'Type: ${content.dishType}'),
      if (content.diet.isNotEmpty)
        AppPill(icon: Icons.eco, label: 'Régime: ${content.diet}'),
      if (content.occasion.isNotEmpty)
        AppPill.orange(
            icon: Icons.celebration_outlined,
            label: 'Occasion: ${content.occasion}'),
    ];
    if (wrap) {
      return Wrap(
          spacing: AppSpacing.s, runSpacing: AppSpacing.s, children: tags);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(spacing: AppSpacing.s, children: tags),
    );
  }
}

/// Ingrédients et équipements, dans une même carte.
class RecipeIngredientsCard extends StatelessWidget {
  const RecipeIngredientsCard(this.content, {super.key});

  final RecipeContent content;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.l,
        children: [
          if (content.ingredients.isNotEmpty)
            RecipeItemList('Ingrédients', content.ingredients),
          if (content.utensils.isNotEmpty)
            RecipeItemList('Équipements', content.utensils),
        ],
      ),
    );
  }
}

class RecipeStepsCard extends StatelessWidget {
  const RecipeStepsCard(this.content, {super.key});

  final RecipeContent content;

  @override
  Widget build(BuildContext context) {
    return AppCard(
        child: RecipeItemList('Étapes', content.steps, numbered: true));
  }
}

/// « Ajouter aux favoris » et « Ajouter à un dossier ».
class RecipeActions extends StatelessWidget {
  const RecipeActions({
    super.key,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onAddToFolder,
  });

  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAddToFolder;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.m,
      children: [
        AppButton.primary(
          label: favoriteLabel(isFavorite: isFavorite),
          icon: isFavorite
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          onPressed: onToggleFavorite,
        ),
        AppButton.secondary(
          label: 'Ajouter à un dossier',
          icon: Icons.folder_outlined,
          onPressed: onAddToFolder,
        ),
      ],
    );
  }
}

String favoriteLabel({required bool isFavorite}) =>
    isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris';
