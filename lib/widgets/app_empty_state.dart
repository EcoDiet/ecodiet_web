import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';
import 'app_button.dart';
import 'app_card.dart';

/// Carte affichée à la place d'un contenu vide ou illisible : ce qui se passe,
/// puis quoi faire. [onRetry] : bouton « Réessayer », après un échec.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState(
      {super.key,
      required this.icon,
      required this.title,
      this.message,
      this.action,
      this.onRetry});

  final IconData icon;
  final String title;
  final String? message;

  /// Bouton sous le texte, pour une autre action que « Réessayer ».
  final Widget? action;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: AppSizes.largeIcon, color: AppColors.lightGreen),
            const SizedBox(height: AppSpacing.s),
            Text(title,
                textAlign: TextAlign.center, style: AppTextStyles.sectionTitle),
            if (message case final message?) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(message,
                  textAlign: TextAlign.center, style: AppTextStyles.detail),
            ],
            if (action case final action?) ...[
              const SizedBox(height: AppSpacing.l),
              action,
            ],
            if (onRetry case final onRetry?) ...[
              const SizedBox(height: AppSpacing.l),
              AppButton.secondary(
                  label: 'Réessayer',
                  icon: Icons.refresh_rounded,
                  onPressed: onRetry),
            ],
          ],
        ),
      ),
    );
  }
}
