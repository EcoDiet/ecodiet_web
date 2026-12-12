import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';

/// Une action du menu « … ».
class AppMenuItem<T> {
  const AppMenuItem({
    required this.value,
    required this.icon,
    required this.label,
    this.danger = false,
    this.enabled = true,
  });

  final T value;
  final IconData icon;
  final String label;

  /// En rouge : l'action détruit.
  final bool danger;
  final bool enabled;
}

/// Bouton « … » qui ouvre un petit menu. [tooltip] dit de quoi il s'agit.
class AppMenuButton<T> extends StatelessWidget {
  const AppMenuButton({
    super.key,
    required this.tooltip,
    required this.items,
    required this.onSelected,
  });

  final String tooltip;
  final List<AppMenuItem<T>> items;

  /// Lu au moment du choix, pas à l'ouverture du menu : ce qu'il modifie a pu
  /// changer entre-temps.
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      tooltip: tooltip,
      icon: const Icon(Icons.more_horiz, color: AppColors.muted),
      iconSize: AppSizes.icon,
      color: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.field),
      onSelected: onSelected,
      itemBuilder: (_) => [for (final item in items) _entry(item)],
    );
  }

  PopupMenuItem<T> _entry(AppMenuItem<T> item) {
    final color = switch (item) {
      AppMenuItem(enabled: false) => AppColors.muted,
      AppMenuItem(danger: true) => AppColors.error,
      _ => AppColors.text,
    };
    return PopupMenuItem(
      value: item.value,
      enabled: item.enabled,
      child: Row(
        children: [
          Icon(item.icon, size: AppSizes.smallIcon, color: color),
          const SizedBox(width: AppSpacing.m),
          Flexible(
            child: Text(item.label,
                style: AppTextStyles.body.copyWith(color: color)),
          ),
        ],
      ),
    );
  }
}
