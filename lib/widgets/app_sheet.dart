import 'package:flutter/material.dart';

import '../utils/app_style.dart';

/// Panneau qui monte du bas de l'écran : titre, puis contenu défilant. Le
/// Future donne ce que le contenu passe à `Navigator.pop`, ou `null` si la
/// personne le referme.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: AppRadius.sheet)),
    builder: (context) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.l, 0, AppSpacing.l, AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: AppTextStyles.sectionTitle),
          ),
          const SizedBox(height: AppSpacing.m),
          builder(context),
        ],
      ),
    ),
  );
}
