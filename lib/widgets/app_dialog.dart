import 'package:flutter/material.dart';

import '../utils/app_style.dart';

/// Fenêtre de l'app : titre, contenu défilant et boutons. À ouvrir avec
/// `showDialog`.
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
  });

  final String title;
  final Widget content;

  /// De la plus discrète à la principale : « Annuler », puis « Enregistrer ».
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.card),
      insetPadding: const EdgeInsets.all(AppSpacing.l),
      titlePadding: const EdgeInsets.fromLTRB(
          AppSpacing.xl, AppSpacing.xl, AppSpacing.xl, AppSpacing.m),
      contentPadding: EdgeInsets.zero,
      actionsPadding: const EdgeInsets.all(AppSpacing.l),
      titleTextStyle: AppTextStyles.sectionTitle,
      contentTextStyle: AppTextStyles.body,
      title: Text(title),
      content: SizedBox(
        width: AppSizes.dialogWidth,
        // La marge est dans la zone défilante : elle ne coupe ni les ombres
        // ni le contour d'un champ.
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl, vertical: AppSpacing.xs),
          child: content,
        ),
      ),
      actions: actions,
    );
  }
}
