import 'package:flutter/material.dart';

import 'app_button.dart';
import 'app_dialog.dart';

/// Demande avant de supprimer ; `true` si la personne confirme.
Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AppDialog(
      title: title,
      content: Text(message),
      actions: [
        AppButton.quiet(
            label: 'Annuler', onPressed: () => Navigator.pop(context, false)),
        AppButton.danger(
            label: 'Supprimer', onPressed: () => Navigator.pop(context, true)),
      ],
    ),
  );
  return confirmed ?? false;
}
