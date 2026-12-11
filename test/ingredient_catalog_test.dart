import 'dart:convert';
import 'dart:io';

import 'package:eco_diet_v0/services/carbon_calculator.dart';
import 'package:eco_diet_v0/services/ingredient_catalog.dart';
import 'package:eco_diet_v0/services/nutrition_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _asset(String name) =>
    jsonDecode(File('assets/data/$name.json').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  final catalog = IngredientCatalog.fromJson(_asset('ingredients'));
  final carbon = CarbonCalculator.fromJson(_asset('carbone'));
  final nutrition = NutritionCalculator.fromJson(_asset('nutrition'));

  test('les calculs donnent les valeurs du fichier pour chaque ingrédient', () {
    expect(catalog.all, hasLength(greaterThan(300)));
    for (final i in catalog.all) {
      final line =
          i.reference == '100 g' ? '100 g de ${i.name}' : '1 ${i.name}';
      final co2 = carbon.evaluate([line])!;
      final food = nutrition.evaluate([line], carbon: carbon)!;
      expect(carbon.analyse(line)!.grams, closeTo(i.grossGrams, 0.01),
          reason: line);
      expect(food.totalGrams, closeTo(i.netGrams, 0.01), reason: line);
      for (final (actual, expected) in [
        (co2.totalKg, i.co2Kg),
        (food.total.kcal, i.kcal),
        (food.total.proteins, i.proteins),
        (food.total.carbs, i.carbs),
        (food.total.fat, i.fat),
        (food.total.fiber, i.fiber),
      ]) {
        expect(actual, closeTo(expected, 0.001 + expected * 0.001),
            reason: line);
      }
    }
  });

  test('le fichier est livré avec l’app', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    addTearDown(() => IngredientCatalog.instance = IngredientCatalog.empty());
    await IngredientCatalog.load();
    expect(IngredientCatalog.instance.all, hasLength(catalog.all.length));
  });

  test('les morceaux ont leur propre produit', () {
    double kcal100(String line) =>
        nutrition.evaluate([line], carbon: carbon)!.per100g.kcal;
    expect(kcal100("2 jaunes d'œufs"), closeTo(307, 1));
    expect(kcal100("2 blancs d'œufs"), closeTo(48.1, 1));
    expect(kcal100('2 oeufs'), closeTo(140, 1));
    expect(kcal100('4 cuisses de poulet'), closeTo(192, 1));
  });

  test('catégories d’une ligne de recette', () {
    final apple = catalog.find('3 pommes')!;
    expect(
        (apple.isDessert, apple.isMeal, apple.isBreakfast), (true, true, true));
    final rabbit = catalog.find('4 cuisses de lapin')!;
    expect(rabbit.name, 'cuisse de lapin');
    expect((rabbit.isDessert, rabbit.isMeal, rabbit.isBreakfast),
        (false, true, false));
    expect(catalog.find("80 g de flocons d'avoine")!.isBreakfast, isTrue);
    expect(catalog.find('un ingrédient mystère'), isNull);
  });
}
