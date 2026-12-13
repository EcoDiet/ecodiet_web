import 'package:flutter/material.dart';

import '../../models/recipe_filters.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';

/// Bouton « Trier » et son menu « Trier par ». Vert quand un tri est choisi ;
/// [showLabel] écrit alors ce tri sur le bouton.
class SortButton extends StatelessWidget {
  const SortButton({
    super.key,
    required this.mode,
    required this.hasGoal,
    required this.onSelected,
    this.showLabel = false,
  });

  final RecipeSortMode mode;

  /// Le tri par objectif demande d'en avoir choisi un.
  final bool hasGoal;
  final bool showLabel;
  final ValueChanged<RecipeSortMode> onSelected;

  bool get _sorted => mode != RecipeSortMode.relevance;

  @override
  Widget build(BuildContext context) {
    final button = PopupMenuButton<RecipeSortMode>(
      tooltip: 'Trier les recettes',
      initialValue: mode,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      offset: const Offset(0, 6),
      color: Colors.white,
      surfaceTintColor: Colors.white,
      menuPadding: const EdgeInsets.symmetric(vertical: 6),
      constraints: const BoxConstraints(minWidth: 250, maxWidth: 280),
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.field),
      borderRadius:
          const BorderRadius.all(Radius.circular(AppSizes.touchTarget / 2)),
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          height: 32,
          child: Text('Trier par',
              style: AppTextStyles.label.copyWith(color: AppColors.muted)),
        ),
        for (final m in sortMenuModes)
          if (m != RecipeSortMode.goal || hasGoal)
            PopupMenuItem(
              value: m,
              height: AppSizes.touchTarget,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: _SortChoice(mode: m, selected: m == mode),
            ),
      ],
      child: _button(),
    );
    // Le choix en cours a déjà son fond vert : sans cela, le menu ajoute une
    // bande grise derrière.
    return Theme(
      data: Theme.of(context).copyWith(highlightColor: Colors.transparent),
      child: button,
    );
  }

  Widget _button() {
    final color = _sorted ? Colors.white : AppColors.green;
    final labelled = _sorted && showLabel;
    return Container(
      constraints: const BoxConstraints(
        minWidth: AppSizes.touchTarget,
        maxWidth: 160,
        minHeight: AppSizes.touchTarget,
      ),
      padding: EdgeInsets.symmetric(horizontal: labelled ? AppSpacing.l : 0),
      decoration: ShapeDecoration(
        color: _sorted ? AppColors.green : Colors.white,
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.sort_rounded, size: AppSizes.icon, color: color),
          if (labelled) ...[
            const SizedBox(width: AppSpacing.s),
            Flexible(
              child: Text(
                mode.shortLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.label.copyWith(color: color),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Un choix du menu ; celui en cours est coché sur fond vert pâle.
class _SortChoice extends StatelessWidget {
  const _SortChoice({required this.mode, required this.selected});

  final RecipeSortMode mode;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.m, vertical: AppSpacing.s),
      decoration: BoxDecoration(
        color: selected ? AppColors.greenTint : null,
        borderRadius: AppRadius.field,
      ),
      child: Row(
        children: [
          Icon(mode.icon,
              size: AppSizes.smallIcon,
              color: selected ? AppColors.green : AppColors.muted),
          const SizedBox(width: AppSpacing.m),
          Expanded(
            child: Text(
              mode.label,
              style: selected
                  ? AppTextStyles.bodyStrong
                      .copyWith(color: AppColors.deepGreen)
                  : AppTextStyles.body,
            ),
          ),
          if (selected)
            const Icon(Icons.check_rounded,
                size: AppSizes.smallIcon, color: AppColors.green),
        ],
      ),
    );
  }
}
