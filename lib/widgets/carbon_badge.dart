import 'package:flutter/material.dart';

import '../services/carbon_calculator.dart';

/// Pastille d'impact carbone (« CO₂ B ») posée sur la photo d'une carte recette.
class CarbonBadge extends StatelessWidget {
  final RecipeCarbon carbon;

  const CarbonBadge({super.key, required this.carbon});

  @override
  Widget build(BuildContext context) {
    final grade = carbon.grade;
    return Tooltip(
      message: 'Impact carbone ${grade.label.toLowerCase()} : '
          '${carbon.intensityLabel} (estimation Agribalyse)',
      child: Container(
        padding: const EdgeInsets.fromLTRB(7, 2, 3, 2),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'CO₂',
              style: TextStyle(
                fontSize: 10,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            Container(
              width: 16,
              height: 16,
              alignment: Alignment.center,
              decoration:
                  BoxDecoration(color: grade.color, shape: BoxShape.circle),
              child: Text(
                grade.letter,
                style: const TextStyle(
                  fontSize: 10,
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
