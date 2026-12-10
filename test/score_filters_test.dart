import 'package:eco_diet_v0/pages/home/filter_panel.dart'
    show gradeRangeLabel, minRatingLabel;
import 'package:eco_diet_v0/pages/home/home_models.dart';
import 'package:eco_diet_v0/pages/home/recipe_filtering.dart';
import 'package:eco_diet_v0/services/carbon_calculator.dart';
import 'package:eco_diet_v0/services/goal_fit.dart';
import 'package:eco_diet_v0/services/nutrition_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

/// Valeurs pour 100 g d'un plat de 1 kg.
RecipeNutrition _dish({
  double kcal = 150,
  double proteins = 5,
  double fiber = 1,
  double sugars = 2,
  double saturatedFat = 1,
  double fruitVeg = 0,
}) =>
    RecipeNutrition(
      per100g: NutritionFacts(
        kj: kcal * 4.184,
        kcal: kcal,
        proteins: proteins,
        fiber: fiber,
        sugars: sugars,
        saturatedFat: saturatedFat,
        salt: 0.5,
      ),
      totalGrams: 1000,
      fruitVegPercent: fruitVeg,
      coverage: 1,
    );

/// Santé A : légumes peu caloriques. Santé E : dessert gras et sucré.
final _healthyDish = _dish(kcal: 60, proteins: 3, fiber: 3.2, fruitVeg: 85);
final _richDessert = _dish(kcal: 420, sugars: 35, saturatedFat: 12);

/// Riche en protéines : très adapté à la prise de masse.
final _proteinDish = _dish(kcal: 160, proteins: 25);

RecipeDisplayModel _recipe(
  String id, {
  RecipeCarbon? carbon,
  RecipeNutrition? health,
  double? rating,
  int ratingCount = 0,
  String? authorId,
  bool authorOfficial = false,
  DateTime? createdAt,
}) =>
    RecipeDisplayModel(
      id: id,
      title: 'Recette $id',
      category: 'plat',
      ingredients: '',
      utensils: '',
      allergens: '',
      duration: '',
      carbon: carbon,
      health: health,
      rating: rating,
      ratingCount: ratingCount,
      authorId: authorId,
      authorOfficial: authorOfficial,
      createdAt: createdAt,
    );

List<String> _ids(List<RecipeDisplayModel> recipes) =>
    [for (final r in recipes) r.id];

List<String> _matching(List<RecipeDisplayModel> recipes, RecipeFilters f,
        {UserGoal? goal}) =>
    _ids([
      for (final r in recipes)
        if (matchesFilters(r, f, goal: goal)) r
    ]);

void main() {
  test('libellés des choix', () {
    expect([for (var i = 0; i < 3; i++) gradeRangeLabel(i)],
        ['A', 'A ou B', 'A à C']);
    expect(minRatingLabel(4), '★ 4 et plus');
    expect(minRatingLabel(4.5), '★ 4,5 et plus');
  });

  group('filtres par scores', () {
    test('impact carbone : notes au plus égales, sans estimation écartée', () {
      final recipes = [
        _recipe('A', carbon: const RecipeCarbon(intensity: 0.8, coverage: 1)),
        _recipe('C', carbon: const RecipeCarbon(intensity: 4, coverage: 1)),
        _recipe('sans'),
      ];
      final f = RecipeFilters.empty()..maxCarbonGrade = CarbonGrade.b;
      expect(_matching(recipes, f), ['A']);
      f.maxCarbonGrade = CarbonGrade.c;
      expect(_matching(recipes, f), ['A', 'C']);
    });

    test('score santé', () {
      expect(_healthyDish.grade, HealthGrade.a);
      expect(_richDessert.grade, HealthGrade.e);
      final recipes = [
        _recipe('A', health: _healthyDish),
        _recipe('E', health: _richDessert),
        _recipe('sans'),
      ];
      final f = RecipeFilters.empty()..maxHealthGrade = HealthGrade.c;
      expect(_matching(recipes, f), ['A']);
    });

    test('note des membres : moyenne minimale, sans note écartée', () {
      final recipes = [
        _recipe('4,5', rating: 4.5, ratingCount: 2),
        _recipe('3,5', rating: 3.5, ratingCount: 4),
        _recipe('sans'),
      ];
      final f = RecipeFilters.empty()..minRating = 4;
      expect(_matching(recipes, f), ['4,5']);
    });

    test("mon objectif : très adaptées seulement, ignoré sans objectif", () {
      final recipes = [
        _recipe('protéines', health: _proteinDish),
        _recipe('dessert', health: _richDessert),
      ];
      final f = RecipeFilters.empty()..goalFitOnly = true;
      expect(_matching(recipes, f, goal: UserGoal.gainMuscle), ['protéines']);
      expect(_matching(recipes, f), ['protéines', 'dessert']);
    });

    test('recettes des membres uniquement', () {
      final recipes = [
        _recipe('membre', authorId: 'u1'),
        _recipe('bridge'),
        // Le catalogue d'origine appartient au compte officiel « ecodiet ».
        _recipe('catalogue', authorId: 'eco', authorOfficial: true),
      ];
      final f = RecipeFilters.empty()..membersOnly = true;
      expect(_matching(recipes, f), ['membre']);
    });

    test('compte, copie et remise à zéro', () {
      final f = RecipeFilters.empty()
        ..maxCarbonGrade = CarbonGrade.a
        ..maxHealthGrade = HealthGrade.b
        ..minRating = 4
        ..goalFitOnly = true
        ..membersOnly = true;
      expect(f.activeCount, 5);
      final copy = f.copy();
      expect(copy.maxHealthGrade, HealthGrade.b);
      expect(copy.activeCount, 5);
      f.reset();
      expect(f.hasAny, isFalse);
      expect(copy.activeCount, 5);
    });
  });

  group('tris', () {
    test('meilleur score santé, sans estimation en dernier', () {
      final sorted = sortRecipes([
        _recipe('sans'),
        _recipe('E', health: _richDessert),
        _recipe('A', health: _healthyDish),
      ], RecipeSortMode.santeAsc);
      expect(_ids(sorted), ['A', 'E', 'sans']);
    });

    test('mieux notées : moyenne, puis nombre de notes', () {
      final sorted = sortRecipes([
        _recipe('sans'),
        _recipe('4,5 ×1', rating: 4.5, ratingCount: 1),
        _recipe('3', rating: 3, ratingCount: 9),
        _recipe('4,5 ×6', rating: 4.5, ratingCount: 6),
      ], RecipeSortMode.noteDesc);
      expect(_ids(sorted), ['4,5 ×6', '4,5 ×1', '3', 'sans']);
    });

    test('adaptées à mon objectif ; ordre gardé sans objectif', () {
      final recipes = [
        _recipe('sans'),
        _recipe('dessert', health: _richDessert),
        _recipe('protéines', health: _proteinDish),
      ];
      expect(
          _ids(sortRecipes(recipes, RecipeSortMode.objectif,
              goal: UserGoal.gainMuscle)),
          ['protéines', 'dessert', 'sans']);
      expect(_ids(sortRecipes(recipes, RecipeSortMode.objectif)),
          ['sans', 'dessert', 'protéines']);
    });

    test('plus récentes, catalogue d’origine en dernier', () {
      final sorted = sortRecipes([
        _recipe('catalogue'),
        _recipe('lundi', authorId: 'u', createdAt: DateTime(2026, 12, 7)),
        _recipe('mercredi', authorId: 'u', createdAt: DateTime(2026, 12, 9)),
      ], RecipeSortMode.recentDesc);
      expect(_ids(sorted), ['mercredi', 'lundi', 'catalogue']);
    });
  });
}
