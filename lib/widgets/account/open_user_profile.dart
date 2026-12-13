import 'package:flutter/material.dart';

/// Ouvre le profil du membre [userId] par-dessus la page.
void openUserProfile(BuildContext context, String userId) {
  Navigator.pushNamed(context, '/user', arguments: {'id': userId});
}
