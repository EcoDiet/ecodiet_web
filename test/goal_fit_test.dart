import 'package:eco_diet_v0/pages/create_account/onboarding_options.dart';
import 'package:eco_diet_v0/services/carbon_calculator.dart';
import 'package:eco_diet_v0/services/goal_fit.dart';
import 'package:eco_diet_v0/services/nutrition_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

/// Recette de [grams] g ; valeurs pour 100 g.
RecipeNutrition dish({
  double kcal = 150,
  double proteins = 5,
  double fiber = 1,
  double sugars = 2,
  double saturatedFat = 1,
  double salt = 0.5,
  double fruitVeg = 0,
  double grams = 1000,
}) =>
    RecipeNutrition(
      per100g: NutritionFacts(
        kj: kcal * 4.184,
        kcal: kcal,
        proteins: proteins,
        fiber: fiber,
        sugars: sugars,
        saturatedFat: saturatedFat,
        salt: salt,
      ),
      totalGrams: grams,
      fruitVegPercent: fruitVeg,
      coverage: 1,
    );

List<String> texts(GoalFit fit) => [for (final r in fit.reasons) r.text];

void main() {
  test("mêmes codes que les choix de l'inscription", () {
    expect(goalOptions.map((o) => o.value),
        UserGoal.values.map((g) => g.code));
    expect(UserGoal.fromCode('gain_muscle'), UserGoal.gainMuscle);
    expect(UserGoal.fromCode('inconnu'), isNull);
    expect(UserGoal.fromCode(null), isNull);
  });

  group('perdre du poids', () {
    test('légumes riches en protéines et en fibres : très adaptée', () {
      final fit = evaluateGoalFit(UserGoal.loseWeight,
          nutrition: dish(kcal: 60, proteins: 4, fiber: 3.5))!;
      expect(fit.level, GoalFitLevel.good);
      expect(texts(fit), [
        'Très peu calorique : 60 kcal pour 100 g',
        'Riche en protéines, qui rassasient',
        'Source de fibres',
      ]);
    });

    test('dessert très calorique et mal noté : peu adapté', () {
      final fit = evaluateGoalFit(UserGoal.loseWeight,
          nutrition: dish(
              kcal: 420, proteins: 5, sugars: 35, saturatedFat: 12))!;
      expect(fit.level, GoalFitLevel.poor);
      expect(texts(fit), contains('Très calorique : 420 kcal pour 100 g'));
      expect(texts(fit), contains('Score santé E'));
    });

    test('la portion compte quand on la connaît', () {
      // 1 kg à 150 kcal pour 100 g : 750 kcal en 2 parts, 375 en 4.
      final copieux = evaluateGoalFit(UserGoal.loseWeight,
          nutrition: dish(kcal: 150, grams: 1200), portions: 2)!;
      expect(texts(copieux), contains('Portion copieuse : 900 kcal'));
      final leger = evaluateGoalFit(UserGoal.loseWeight,
          nutrition: dish(kcal: 150, grams: 1000), portions: 4)!;
      expect(texts(leger), contains('Portion légère : 375 kcal'));
    });
  });

  group('prendre de la masse', () {
    test('plat riche en protéines, protéines par portion', () {
      // 25 g de protéines pour 100 g sur 160 kcal : 63 % des calories.
      final fit = evaluateGoalFit(UserGoal.gainMuscle,
          nutrition: dish(kcal: 160, proteins: 25, grams: 800),
          portions: 4)!;
      expect(fit.level, GoalFitLevel.good);
      expect(fit.points, 4);
      expect(texts(fit), contains('50 g de protéines par portion'));
    });

    test('salade légère sans protéines : peu adaptée', () {
      final fit = evaluateGoalFit(UserGoal.gainMuscle,
          nutrition: dish(kcal: 40, proteins: 0.8, fruitVeg: 90))!;
      expect(fit.level, GoalFitLevel.poor);
    });
  });

  test('manger équilibré : score santé, fruits et légumes, fibres', () {
    final fit = evaluateGoalFit(UserGoal.eatHealthy,
        nutrition: dish(kcal: 60, proteins: 3, fiber: 3.2, fruitVeg: 85))!;
    expect(fit.level, GoalFitLevel.good);
    expect(texts(fit).first, startsWith('Score santé A'));
    expect(texts(fit), contains('85 % de fruits, légumes et légumineuses'));
  });

  test("maintenir son poids : ni bonus ni malus, verdict moyen", () {
    final fit = evaluateGoalFit(UserGoal.maintain,
        nutrition: dish(kcal: 200, proteins: 5, sugars: 10, saturatedFat: 3))!;
    expect(fit.reasons, isEmpty);
    expect(fit.level, GoalFitLevel.fair);
  });

  test('réduire son empreinte carbone : note carbone et saison', () {
    const low = RecipeCarbon(intensity: 0.8, coverage: 1);
    const high = RecipeCarbon(intensity: 20, coverage: 1);
    final good =
        evaluateGoalFit(UserGoal.reduceCarbon, carbon: low, inSeason: true)!;
    expect(good.points, 3);
    expect(texts(good), ['Impact carbone très faible (A)', 'Produits frais de saison']);
    expect(evaluateGoalFit(UserGoal.reduceCarbon, carbon: high)!.level,
        GoalFitLevel.poor);
  });

  test('données manquantes : pas de verdict', () {
    expect(evaluateGoalFit(UserGoal.loseWeight), isNull);
    expect(evaluateGoalFit(UserGoal.reduceCarbon, nutrition: dish()), isNull);
  });
}
