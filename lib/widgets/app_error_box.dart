import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';

/// Refus ou erreur d'un formulaire, sur fond rouge clair. Annoncé aux lecteurs
/// d'écran dès qu'il apparaît.
class AppErrorBox extends StatelessWidget {
  const AppErrorBox(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.m),
        decoration: const BoxDecoration(
            color: AppColors.redTint, borderRadius: AppRadius.field),
        child: Row(children: [
          const Icon(Icons.error_outline_rounded,
              color: AppColors.error, size: AppSizes.icon),
          const SizedBox(width: AppSpacing.s),
          Expanded(child: Text(message, style: AppTextStyles.body)),
        ]),
      ),
    );
  }
}
