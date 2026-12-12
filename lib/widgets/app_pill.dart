import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';

/// Pastille d'information, non cliquable : verte par défaut.
class AppPill extends StatelessWidget {
  const AppPill({super.key, required this.label, this.icon})
      : _background = AppColors.greenTint,
        _foreground = AppColors.deepGreen;

  /// Fond vert plein : ce qui ressort parmi des pastilles vertes.
  const AppPill.strong({super.key, required this.label, this.icon})
      : _background = AppColors.green,
        _foreground = Colors.white;

  /// Information sans couleur particulière.
  const AppPill.neutral({super.key, required this.label, this.icon})
      : _background = AppColors.sand,
        _foreground = AppColors.text;

  const AppPill.orange({super.key, required this.label, this.icon})
      : _background = AppColors.orangeTint,
        _foreground = AppColors.orangeText;

  /// Mise en garde (allergène).
  const AppPill.red({super.key, required this.label, this.icon})
      : _background = AppColors.redTint,
        _foreground = AppColors.redText;

  final IconData? icon;
  final String label;
  final Color _background;
  final Color _foreground;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration:
          ShapeDecoration(color: _background, shape: const StadiumBorder()),
      child: Padding(
        padding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: AppSpacing.xs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon case final icon?) ...[
              Icon(icon, size: 15, color: _foreground),
              const SizedBox(width: AppSpacing.xs),
            ],
            // Un texte long passe à la ligne au lieu de déborder.
            Flexible(
              child: Text(label,
                  style: AppTextStyles.label.copyWith(color: _foreground)),
            ),
          ],
        ),
      ),
    );
  }
}
