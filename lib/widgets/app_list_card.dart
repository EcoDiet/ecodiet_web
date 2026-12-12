import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';
import 'app_card.dart';

/// Lignes réunies dans une même carte, séparées par un trait.
class AppListCard extends StatelessWidget {
  const AppListCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0)
              const Divider(
                  height: 1, thickness: 1, color: AppColors.cardDivider),
            child,
          ],
        ],
      ),
    );
  }
}

/// Ligne cliquable d'une [AppListCard] : icône, titre, détail et flèche.
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  /// Icône et titre en rouge (déconnexion).
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.l),
            child: Row(
              children: [
                Icon(icon,
                    size: AppSizes.icon,
                    color: danger ? AppColors.error : AppColors.green),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: danger
                              ? AppTextStyles.bodyStrong
                                  .copyWith(color: AppColors.error)
                              : AppTextStyles.bodyStrong),
                      if (subtitle case final subtitle?)
                        Text(subtitle, style: AppTextStyles.detail),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s),
                const Icon(Icons.chevron_right,
                    size: AppSizes.icon, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
