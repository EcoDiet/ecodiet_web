import 'dart:typed_data';

/// Recette prête à publier, telle que le formulaire la remplit.
class RecipeDraft {
  const RecipeDraft({
    required this.title,
    required this.photo,
    required this.durationMinutes,
    required this.dishTypeId,
    required this.dietId,
    required this.ingredients,
    required this.steps,
    required this.portions,
    this.allergens = const [],
    this.occasions = const [],
  });

  final String title;

  /// Photo déjà réduite par le sélecteur (1 600 px de côté au plus).
  final Uint8List photo;
  final int durationMinutes;
  final int dishTypeId;
  final int dietId;

  /// Lignes complètes : « 200 g de farine ».
  final List<String> ingredients;
  final List<String> steps;

  /// Nombre de portions, de 1 à 50.
  final int portions;
  final List<int> allergens;
  final List<int> occasions;
}
