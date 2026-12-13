import 'package:flutter/material.dart';

import '../../services/review_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/relative_date.dart';
import '../../utils/text_labels.dart' show countLabel, formatRating;
import '../../widgets/account/open_user_profile.dart';
import '../../widgets/account/profile_avatar.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_menu_button.dart';

/// Étoiles pleines, demi et vides pour une moyenne de 0 à 5.
class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            value >= i - 0.25
                ? Icons.star_rounded
                : value >= i - 0.75
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded,
            size: AppSizes.icon,
            color: AppColors.star,
          ),
      ],
    );
  }
}

/// Moyenne de la recette et note de la personne.
class RatingCard extends StatelessWidget {
  const RatingCard({
    super.key,
    required this.summary,
    required this.myRating,
    required this.isLoggedIn,
    required this.isMyRecipe,
    required this.onRate,
  });

  final RatingSummary summary;
  final int? myRating;
  final bool isLoggedIn;

  /// Son auteur ne la note pas.
  final bool isMyRecipe;

  /// `null` pendant un envoi.
  final ValueChanged<int>? onRate;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.s,
        children: [_average(), _mine()],
      ),
    );
  }

  Widget _average() {
    final average = summary.average;
    if (average == null) {
      return Text('Pas encore de note.', style: AppTextStyles.body);
    }
    return Wrap(
      spacing: AppSpacing.s,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        RatingStars(value: average),
        Text(formatRating(average), style: AppTextStyles.sectionTitle),
        Text('· ${countLabel(summary.ratingCount, 'note')}',
            style: AppTextStyles.detail),
      ],
    );
  }

  Widget _mine() {
    if (isMyRecipe) {
      return Text(
        "C'est ta recette : les autres membres la notent et la commentent.",
        style: AppTextStyles.detail,
      );
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(isLoggedIn ? 'Ta note :' : 'Noter :', style: AppTextStyles.body),
        const SizedBox(width: AppSpacing.xs),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [for (var i = 1; i <= 5; i++) _star(i)],
        ),
        if (myRating != null)
          Text('touche ta note pour la retirer', style: AppTextStyles.detail),
      ],
    );
  }

  Widget _star(int value) {
    final onRate = this.onRate;
    return AppIconButton(
      icon: value <= (myRating ?? 0)
          ? Icons.star_rounded
          : Icons.star_outline_rounded,
      tooltip:
          value == myRating ? 'Retirer ma note' : countLabel(value, 'étoile'),
      color: AppColors.star,
      onPressed: onRate == null ? null : () => onRate(value),
    );
  }
}

enum _CommentAction { delete, report }

/// Un commentaire : son auteur, sa date, son texte et ce qu'on peut en faire.
class CommentTile extends StatelessWidget {
  const CommentTile({
    super.key,
    required this.comment,
    required this.isReported,
    this.onDelete,
    this.onReport,
  });

  final RecipeComment comment;

  /// Déjà signalé par la personne connectée.
  final bool isReported;

  /// `null` si la personne n'en a pas le droit.
  final VoidCallback? onDelete;
  final VoidCallback? onReport;

  static const double _photoRadius = 18;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.l, AppSpacing.s, AppSpacing.xs, AppSpacing.m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _author(context),
                Padding(
                  // Aligné sous le pseudo.
                  padding: const EdgeInsets.only(
                      left: 2 * _photoRadius + AppSpacing.m),
                  child: _text(),
                ),
              ],
            ),
          ),
          if (onDelete != null || onReport != null) _menu(),
        ],
      ),
    );
  }

  /// Photo, pseudo et date : une seule zone, assez grande pour le doigt, qui
  /// ouvre le profil. Annoncée d'un bloc par les lecteurs d'écran.
  Widget _author(BuildContext context) {
    final pseudo = comment.authorPseudo;
    final date = relativeDate(comment.createdAt);
    return InkWell(
      borderRadius: AppRadius.field,
      onTap: () => openUserProfile(context, comment.authorId),
      child: Semantics(
        button: true,
        label: 'Profil de @$pseudo, $date',
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.touchTarget),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.m,
            children: [
              ProfileAvatar(
                  pseudo: pseudo,
                  photo: comment.authorPhoto,
                  radius: _photoRadius),
              Flexible(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.s,
                  children: [
                    Text('@$pseudo',
                        style: AppTextStyles.bodyStrong
                            .copyWith(color: AppColors.green)),
                    Text(date, style: AppTextStyles.detail),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _text() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(comment.text, style: AppTextStyles.body),
        if (comment.hidden)
          Text(
            'Masqué après plusieurs signalements : toi seul le vois.',
            style: AppTextStyles.detail.copyWith(color: AppColors.error),
          ),
      ],
    );
  }

  Widget _menu() {
    return AppMenuButton<_CommentAction>(
      tooltip: 'Options du commentaire',
      onSelected: (action) => switch (action) {
        _CommentAction.delete => onDelete?.call(),
        _CommentAction.report => onReport?.call(),
      },
      items: [
        if (onDelete != null)
          const AppMenuItem(
              value: _CommentAction.delete,
              icon: Icons.delete_outline,
              label: 'Supprimer',
              danger: true),
        if (onReport != null)
          AppMenuItem(
              value: _CommentAction.report,
              icon: Icons.flag_outlined,
              label: isReported ? 'Déjà signalé' : 'Signaler',
              enabled: !isReported),
      ],
    );
  }
}
