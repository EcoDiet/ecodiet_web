import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';

/// Message bref en bas de l'écran : « Profil enregistré. »
void showAppMessage(BuildContext context, String text) =>
    appMessenger(context)(text);

/// [showAppMessage] à préparer avant une attente : le message s'affichera même
/// si la personne a quitté la page entre-temps.
void Function(String text) appMessenger(BuildContext context) {
  // Sur un grand écran, un message large comme la fenêtre se lirait mal.
  final wide = MediaQuery.sizeOf(context).width >
      AppSizes.dialogWidth + 2 * AppSpacing.xxl;
  final messenger = ScaffoldMessenger.of(context);
  return (text) => messenger.showSnackBar(SnackBar(
        content: Text(text, style: AppTextStyles.message),
        behavior: SnackBarBehavior.floating,
        width: wide ? AppSizes.dialogWidth : null,
        backgroundColor: AppColors.text,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.field),
      ));
}
