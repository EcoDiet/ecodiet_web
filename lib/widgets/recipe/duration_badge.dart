import 'package:flutter/material.dart';

/// Durée posée sur la photo. Même taille que les autres badges de la photo
/// (saison, scores), partagés avec le fil et la publication.
class DurationBadge extends StatelessWidget {
  const DurationBadge(this.duration, {super.key});

  final String duration;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: ShapeDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_outlined, size: 11, color: Colors.white),
          const SizedBox(width: 3),
          Text(
            duration,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
