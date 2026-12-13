import 'package:flutter/material.dart';

import '../account/public_profile_editor.dart';

/// Ouvre le formulaire de publication, après avoir demandé un pseudo à qui
/// n'en a pas. Répond au retour : vrai si le formulaire s'est ouvert, à
/// l'appelant de recharger ses recettes.
Future<bool> openPublish(BuildContext context) async {
  final ready = await ensurePublicProfile(context,
      reason:
          'Tes recettes seront signées de ton pseudo : choisis-le avant de publier.');
  if (!ready || !context.mounted) return false;
  await Navigator.pushNamed(context, '/publish');
  return true;
}
