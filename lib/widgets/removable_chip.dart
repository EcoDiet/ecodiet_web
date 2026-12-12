import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';

/// Choix en cours (filtre, tri), avec une croix : toucher la pastille le
/// retire.
class RemovableChip extends StatelessWidget {
  const RemovableChip({
    super.key,
    required this.label,
    required this.semanticsLabel,
    required this.onRemove,
  });

  final String label;

  /// Ce que fait la pastille, pour les lecteurs d'écran : « Retirer Ail ».
  final String semanticsLabel;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: semanticsLabel,
      onTap: onRemove,
      excludeSemantics: true,
      child: Material(
        color: AppColors.greenTint,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onRemove,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.m, AppSpacing.s, AppSpacing.s, AppSpacing.s),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Un nom long passe à la ligne au lieu de déborder.
                Flexible(
                  child: Text(label,
                      style: AppTextStyles.label
                          .copyWith(color: AppColors.deepGreen)),
                ),
                const SizedBox(width: AppSpacing.xs),
                const Icon(Icons.close_rounded,
                    size: 15, color: AppColors.deepGreen),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
