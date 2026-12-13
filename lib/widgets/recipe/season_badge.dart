import 'package:flutter/material.dart';
import '../../utils/app_colors.dart';

/// Pastille « De saison » posée sur la photo d'une carte recette.
class SeasonBadge extends StatelessWidget {
  const SeasonBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.eco, size: 11, color: Colors.white),
          SizedBox(width: 3),
          Text(
            'De saison',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
