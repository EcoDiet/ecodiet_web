import '../../models/recipe.dart';
import '../../services/carbon_calculator.dart';
import '../../services/nutrition_calculator.dart';
import '../../services/recipe_text.dart';
import '../../services/season_calendar.dart';
import '../../services/taste_logic.dart' show recipeIngredientLines;
import '../../utils/text_labels.dart';

/// Une recette prête à afficher : textes nettoyés, libellés en français et
/// scores calculés.
class RecipeContent {
  /// [fallbackType] : type de plat donné par la carte d'où l'on vient, repris
  /// si la recette n'a pas le sien. [month] : mois du calendrier de saison.
  factory RecipeContent(RecipeDetails details,
      {String? fallbackType, int? month}) {
    final ingredients = [for (final i in details.ingredients) i.name];
    final minutes = details.recipe.durationMinutes;
    return RecipeContent._(
      details: details,
      category: _category(details, fallbackType),
      duration: formatDuration(minutes),
      difficulty: difficultyLabel(minutes),
      allergens: _allergens(details.allergens),
      dishType: typeDisplayLabel(displayLabel(details.dishType?.label ?? '')),
      diet: dietDisplayLabel(details.diet?.label ?? ''),
      occasion: details.occasions.isEmpty
          ? ''
          : capitalizeFirst(displayLabel(details.occasions.first.label)),
      ingredients: recipeIngredientLines(ingredients),
      utensils: [for (final u in details.utensils) displayLabel(u.name)],
      steps: [
        for (final step in parseSteps(details.recipe.steps))
          frenchRecipeText(step),
      ],
      nutrition: NutritionCalculator.instance.evaluate(ingredients),
      carbon: CarbonCalculator.instance.evaluate(ingredients),
      inSeason: SeasonCalendar.instance
              .evaluate(ingredients, month ?? DateTime.now().month)
              ?.inSeason ??
          false,
    );
  }

  const RecipeContent._({
    required this.details,
    required this.category,
    required this.duration,
    required this.difficulty,
    required this.allergens,
    required this.dishType,
    required this.diet,
    required this.occasion,
    required this.ingredients,
    required this.utensils,
    required this.steps,
    required this.nutrition,
    required this.carbon,
    required this.inSeason,
  });

  final RecipeDetails details;

  /// Type de plat (« Plat principal »), sinon le régime, sinon `null`.
  final String? category;
  final String duration;
  final String difficulty;

  /// Tous les allergènes, sans doublon : n'en montrer qu'un ferait croire à
  /// une personne allergique que la recette ne contient pas les autres.
  final List<String> allergens;

  /// Chaînes vides si la recette ne les donne pas.
  final String dishType;
  final String diet;
  final String occasion;

  /// Lignes avec quantités, même règle que le détail du swipe.
  final List<String> ingredients;
  final List<String> utensils;
  final List<String> steps;

  /// `null` sans estimation fiable (trop d'ingrédients inconnus).
  final RecipeNutrition? nutrition;
  final RecipeCarbon? carbon;
  final bool inSeason;

  String get id => details.recipe.recipeId;
  String get title => details.recipe.title;
  String get photo => details.recipe.photo;
  int? get portions => details.portions;

  static String? _category(RecipeDetails details, String? fallbackType) {
    final type = typeDisplayLabel(
        displayLabel(details.dishType?.label ?? fallbackType ?? ''));
    if (type.isNotEmpty) return type;
    final diet = dietDisplayLabel(details.diet?.label ?? '');
    return diet.isEmpty ? null : diet;
  }

  static List<String> _allergens(List<Allergen> allergens) =>
      ({for (final a in allergens) allergenDisplayLabel(a.label)}..remove(''))
          .toList();
}
