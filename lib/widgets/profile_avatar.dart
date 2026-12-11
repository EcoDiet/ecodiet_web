import 'package:flutter/material.dart';

import '../services/ecodiet_api.dart' show recetteImageUrl;
import '../utils/app_colors.dart';

const _green = AppColors.green;

/// Photo de profil ronde, ou l'initiale du pseudo sans photo.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.pseudo,
    this.photo,
    this.radius = 20,
  });

  final String pseudo;

  /// Chemin dans le bucket `recettes`, ou `null`.
  final String? photo;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final url = photo == null ? '' : recetteImageUrl(photo!);
    final letter = pseudo.trim().isEmpty ? '?' : pseudo.trim()[0].toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundColor: _green.withValues(alpha: 0.15),
      foregroundImage: url.isEmpty ? null : NetworkImage(url),
      child: Text(
        letter,
        style: TextStyle(
          fontSize: radius * 0.9,
          fontWeight: FontWeight.bold,
          color: _green,
        ),
      ),
    );
  }
}

/// « par @pseudo » avec la photo de l'auteur ; ouvre son profil.
/// Sans profil public, affiche seulement « Recette d'un membre ».
class AuthorLink extends StatelessWidget {
  const AuthorLink({
    super.key,
    required this.userId,
    this.pseudo,
    this.photo,
    this.official = false,
  });

  final String userId;
  final String? pseudo;
  final String? photo;

  /// Compte officiel d'EcoDiet : badge après le pseudo.
  final bool official;

  @override
  Widget build(BuildContext context) {
    final p = pseudo;
    if (p == null) {
      return Text("Recette d'un membre",
          style: TextStyle(fontSize: 13, color: Colors.grey[700]));
    }
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () =>
            Navigator.pushNamed(context, '/user', arguments: {'id': userId}),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ProfileAvatar(pseudo: p, photo: photo, radius: 14),
              const SizedBox(width: 8),
              Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: 'par ',
                      style: TextStyle(color: Colors.grey[700])),
                  TextSpan(
                    text: '@$p',
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, color: _green),
                  ),
                  if (official) ...[
                    const TextSpan(text: ' '),
                    const WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: OfficialBadge(),
                    ),
                  ],
                ]),
                style: const TextStyle(fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Coche du compte officiel d'EcoDiet, avec son explication au survol et
/// pour les lecteurs d'écran.
class OfficialBadge extends StatelessWidget {
  const OfficialBadge({super.key, this.size = 16});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: "Compte officiel d'EcoDiet",
      child: Semantics(
        label: "Compte officiel d'EcoDiet",
        child: Icon(Icons.verified, size: size, color: _green),
      ),
    );
  }
}
