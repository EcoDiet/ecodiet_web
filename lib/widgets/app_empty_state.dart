import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';
import 'app_card.dart';

/// Carte affichée à la place d'un contenu vide ou illisible : ce qui se passe,
/// puis quoi faire.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState(
      {super.key, required this.icon, required this.title, this.message});

  final IconData icon;
  final String title;
  final String? message;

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
          ],
        ),
      ),
    );
  }
}
