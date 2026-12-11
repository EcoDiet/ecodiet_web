import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:eco_diet_v0/services/carbon_calculator.dart';
import 'package:eco_diet_v0/services/nutrition_calculator.dart';
import 'package:eco_diet_v0/services/photo_storage.dart';
import 'package:eco_diet_v0/services/recipe_draft.dart';
import 'package:eco_diet_v0/services/season_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Les vrais fichiers embarqués : une recette publiée est notée comme le catalogue.
  final calculator = CarbonCalculator.fromJson(
    jsonDecode(File('assets/data/carbone.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final calendar = SeasonCalendar.fromJson(
    jsonDecode(File('assets/data/saison.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final nutrition = NutritionCalculator.fromJson(
    jsonDecode(File('assets/data/nutrition.json').readAsStringSync())
        as Map<String, dynamic>,
  );

  group('ingredientLine', () {
    test('masse, volume et cuillères', () {
      expect(composeIngredientLine(200, IngredientUnit.gram, 'farine'),
          '200 g de farine');
      expect(
          composeIngredientLine(
              1.5, IngredientUnit.kilogram, 'pommes de terre'),
          '1,5 kg de pommes de terre');
      expect(
          composeIngredientLine(2, IngredientUnit.tablespoon, 'huile d\'olive'),
          "2 cuillères à soupe d'huile d'olive");
      expect(composeIngredientLine(1, IngredientUnit.teaspoon, 'sel'),
          '1 cuillère à café de sel');
      expect(composeIngredientLine(20, IngredientUnit.centiliter, 'eau'),
          "20 cl d'eau");
      expect(composeIngredientLine(2, IngredientUnit.pinch, 'poivre'),
          '2 pincées de poivre');
    });

    test('pièces : le premier mot passe au pluriel', () {
      expect(composeIngredientLine(3, IngredientUnit.piece, 'tomate'),
          '3 tomates');
      expect(composeIngredientLine(2, IngredientUnit.piece, "gousse d'ail"),
          "2 gousses d'ail");
      expect(
          composeIngredientLine(1, IngredientUnit.piece, 'oignon'), '1 oignon');
      expect(composeIngredientLine(4, IngredientUnit.piece, 'poireaux'),
          '4 poireaux');
    });

    test('sans quantité ou sans nom', () {
      expect(
          composeIngredientLine(null, IngredientUnit.gram, '  sel  '), 'sel');
      expect(composeIngredientLine(200, IngredientUnit.gram, '   '), '');
    });
  });

  test('parseQuantity', () {
    expect(parseQuantity('1,5'), 1.5);
    expect(parseQuantity(' 200 '), 200);
    expect(parseQuantity('1/2'), 0.5);
    expect(parseQuantity(''), isNull);
    expect(parseQuantity('abc'), isNull);
    expect(parseQuantity('0'), isNull);
    expect(parseQuantity('1/0'), isNull);
  });

  test('statut des lignes : reconnue, négligeable, inconnue', () {
    expect(lineStatus('200 g de tomates', calculator: calculator),
        LineStatus.recognized);
    expect(lineStatus('1 pincée de sel', calculator: calculator),
        LineStatus.negligible);
    expect(
        lineStatus('3 zorglubs', calculator: calculator), LineStatus.unknown);
  });

  test('scores du brouillon : même calcul que le catalogue', () {
    final lines = [
      composeIngredientLine(400, IngredientUnit.gram, 'courgettes'),
      composeIngredientLine(2, IngredientUnit.piece, 'carotte'),
      composeIngredientLine(1, IngredientUnit.teaspoon, 'sel'),
    ];
    final scores = scoreDraft(lines,
        month: 7,
        calculator: calculator,
        calendar: calendar,
        nutrition: nutrition);
    expect(scores.carbon, isNotNull);
    expect(scores.carbon!.grade, CarbonGrade.a);
    expect(scores.carbon!.intensity,
        closeTo(calculator.evaluate(lines)!.intensity, 1e-9));
    expect(scores.recognized, 2);
    expect(scores.counted, 2);
    expect(scores.season, isNotNull);
    // Courgettes et carottes salées : score santé A, comme au catalogue.
    expect(scores.health, isNotNull);
    expect(scores.health!.grade, HealthGrade.a);
    expect(scores.health!.fruitVegPercent, greaterThan(80));
  });

  test('scores du brouillon : pas de note sous 75 % de lignes reconnues', () {
    final scores = scoreDraft(['200 g de tomates', '3 zorglubs'],
        month: 7,
        calculator: calculator,
        calendar: calendar,
        nutrition: nutrition);
    expect(scores.carbon, isNull);
    expect(scores.health, isNull);
    expect(scores.recognized, 1);
    expect(scores.counted, 2);
  });

  test('productName extrait le produit d\'une ligne du catalogue', () {
    expect(
        productName('3 cuillères à soupe de sauce nuoc mam'), 'sauce nuoc mam');
    expect(productName("2 gousses d'ail"), 'ail');
    expect(productName('500 g de pâtes'), 'pâtes');
    expect(productName('1 tablette de bouillon de boeuf'), 'bouillon de boeuf');
    expect(productName('4 tomates, coupées en dés'), 'tomates');
    expect(productName('2 kg"'), isNull);
    expect(productName('1 courge butternut de 1 kg'), 'courge butternut');
    expect(productName('1 poulet d\'environ 1,5 kg'), 'poulet');
  });

  test('suggestions : fréquentes d\'abord, toutes reconnues', () {
    final suggestions = ingredientSuggestions(
      [
        '2 tomates', '3 tomates', '500 g de tomates', //
        '200 g de farine', '1 zorglub',
      ],
      seasonNames: ['Courgette'],
      calculator: calculator,
    );
    expect(suggestions.first, 'tomates');
    expect(suggestions, containsAll(['farine', 'courgette']));
    expect(suggestions, isNot(contains('zorglub')));
  });

  test('matchingSuggestions : sans accents, début de mot d\'abord', () {
    final list = ['tomates', 'crème fraîche', 'sucre de canne', 'citron'];
    expect(matchingSuggestions(list, 'creme'), ['crème fraîche']);
    expect(matchingSuggestions(list, 'c'),
        ['crème fraîche', 'citron', 'sucre de canne']);
    expect(matchingSuggestions(list, '  '), isEmpty);
  });

  test('type de photo reconnu à ses premiers octets', () {
    Uint8List bytes(List<int> b) =>
        Uint8List.fromList([...b, ...List.filled(16, 0)]);
    expect(PhotoStorage.imageContentType(bytes([0xFF, 0xD8, 0xFF, 0xE0])),
        'image/jpeg');
    expect(PhotoStorage.imageContentType(bytes([0x89, 0x50, 0x4E, 0x47])),
        'image/png');
    expect(
        PhotoStorage.imageContentType(Uint8List.fromList([
          0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50, //
        ])),
        'image/webp');
    expect(
        PhotoStorage.imageContentType(bytes([0x47, 0x49, 0x46, 0x38])), isNull);
    expect(PhotoStorage.imageContentType(Uint8List(0)), isNull);
  });
}
