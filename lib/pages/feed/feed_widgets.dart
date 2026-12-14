import 'package:flutter/material.dart';

import '../../models/recipe_display.dart';
import '../../services/favorites_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/relative_date.dart';
import '../../utils/text_labels.dart';
import '../../widgets/account/open_user_profile.dart';
import '../../widgets/account/profile_avatar.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/recipe/carbon_badge.dart';
import '../../widgets/recipe/health_badge.dart';
import '../../widgets/recipe/open_recipe.dart';
import '../../widgets/recipe/recipe_card.dart' show GoalFitPill;
import '../../widgets/recipe/recipe_photo.dart';
import '../../widgets/recipe/season_badge.dart';

/// Une recette du fil : l'auteur, la photo avec ses notes, le titre.
class FeedPost extends StatelessWidget {
  const FeedPost({
    super.key,
    required this.recipe,
    required this.onToggleFavorite,
  });

  final RecipeDisplayModel recipe;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _author(context),
          Semantics(
            button: true,
            label: 'Ouvrir la recette ${recipe.title}',
            child: InkWell(
              onTap: () => openRecipe(context, recipe),
              child: AspectRatio(aspectRatio: 4 / 3, child: _photo()),
            ),
          ),
          Row(
            children: [
              Expanded(child: _title(context)),
              _FavoriteButton(recipeId: recipe.id, onToggle: onToggleFavorite),
              const SizedBox(width: AppSpacing.s),
            ],
          ),
        ],
      ),
    );
  }

  /// Photo, pseudo et date ; ouvre le profil de l'auteur.
  Widget _author(BuildContext context) {
    final pseudo = recipe.authorPseudo;
    final authorId = recipe.authorId;
    return InkWell(
      onTap: authorId == null ? null : () => openUserProfile(context, authorId),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.m),
        child: Row(
          children: [
            ProfileAvatar(
                pseudo: pseudo ?? '?', photo: recipe.authorPhoto, radius: 18),
            const SizedBox(width: AppSpacing.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(pseudo == null ? 'Un membre' : '@$pseudo',
                      style: AppTextStyles.bodyStrong),
                  if (recipe.createdAt case final date?)
                    Text(relativeDate(date.toLocal()),
                        style: AppTextStyles.detail),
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
        RecipePhoto(imageUrl: recipe.imageUrl, leafSize: 56),
        if (recipe.inSeason)
          const Positioned(
              top: AppSpacing.m, left: AppSpacing.m, child: SeasonBadge()),
        Positioned(
          bottom: AppSpacing.m,
          left: AppSpacing.m,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (recipe.carbon case final carbon?) CarbonBadge(carbon: carbon),
              if (recipe.carbon != null && recipe.health != null)
                const SizedBox(width: AppSpacing.xs),
              if (recipe.health case final health?)
                HealthBadge(nutrition: health),
            ],
          ),
        ),
        Positioned(
          bottom: AppSpacing.m,
          right: AppSpacing.m,
          child: GoalFitPill(recipe: recipe),
        ),
      ],
    );
  }

  /// Titre, puis « ★ 4,5 (2) · Plat principal · 35 min ».
  Widget _title(BuildContext context) {
    final details = [
      if (recipe.rating case final rating?)
        '★ ${formatRating(rating)} (${recipe.ratingCount})',
      typeDisplayLabel(recipe.category),
      recipe.duration,
    ].where((part) => part.isNotEmpty).join(' · ');
    return InkWell(
      onTap: () => openRecipe(context, recipe),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(recipe.title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.sectionTitle),
            const SizedBox(height: AppSpacing.xs),
            Text(details, style: AppTextStyles.detail),
          ],
        ),
      ),
    );
  }
}

/// Cœur des favoris, à jour quand un favori change ailleurs.
class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton({required this.recipeId, required this.onToggle});

  final String recipeId;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: FavoritesService(),
      builder: (context, _) {
        final favorite = FavoritesService().isFavorite(recipeId);
        return AppIconButton(
          icon:
              favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          tooltip: favorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
          color: AppColors.heart,
          onPressed: onToggle,
        );
      },
    );
  }
}
