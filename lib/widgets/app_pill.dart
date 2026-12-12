import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';

/// Pastille d'information, non cliquable : verte, ou orange avec
/// [AppPill.orange].
class AppPill extends StatelessWidget {
  const AppPill({super.key, required this.icon, required this.label})
      : _background = AppColors.greenTint,
        _foreground = AppColors.deepGreen;

  const AppPill.orange({super.key, required this.icon, required this.label})
      : _background = AppColors.orangeTint,
        _foreground = AppColors.orangeText;

  final IconData icon;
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
            Icon(icon, size: 15, color: _foreground),
            const SizedBox(width: AppSpacing.xs),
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
