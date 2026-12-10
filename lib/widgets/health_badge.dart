import 'package:flutter/material.dart';

import '../services/nutrition_calculator.dart';

/// Pastille du score santé (« Santé B ») posée sur la photo d'une carte recette.
class HealthBadge extends StatelessWidget {
  const HealthBadge({super.key, required this.nutrition});

  final RecipeNutrition nutrition;

  @override
  Widget build(BuildContext context) {
    final grade = nutrition.grade;
    return Tooltip(
      message: 'Note santé ${grade.label.toLowerCase()} '
          '(méthode Nutri-Score, estimation Ciqual)',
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
              'Santé',
              style: TextStyle(
                fontSize: 10,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            GradeDot(letter: grade.letter, color: grade.color, size: 16),
          ],
        ),
      ),
    );
  }
}

/// Lettre de note dans un rond de couleur.
class GradeDot extends StatelessWidget {
  const GradeDot({
    super.key,
    required this.letter,
    required this.color,
    this.size = 32,
  });

  final String letter;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text(
        letter,
        style: TextStyle(
          fontSize: size * 0.55,
          color: Colors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
