import 'dart:convert';
import 'dart:io';

import 'package:eco_diet_v0/models/recette.dart';
import 'package:eco_diet_v0/pages/home/home_models.dart';
import 'package:eco_diet_v0/pages/home/recipe_card.dart';
import 'package:eco_diet_v0/pages/recipe_infos/recipe_info_widgets.dart';
import 'package:eco_diet_v0/services/carbon_calculator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Le vrai fichier embarqué : vérifie aussi qu'il reste lisible par l'app.
  final calculator = CarbonCalculator.fromJson(
    jsonDecode(File('assets/data/carbone.json').readAsStringSync())
        as Map<String, dynamic>,
  );

  test('seuils des classes A à E', () {
    expect(CarbonGrade.of(0.6), CarbonGrade.a);
    expect(CarbonGrade.of(1.5), CarbonGrade.b);
    expect(CarbonGrade.of(4.9), CarbonGrade.c);
    expect(CarbonGrade.of(9.9), CarbonGrade.d);
    expect(CarbonGrade.of(10), CarbonGrade.e);
  });

  test('plat de légumes : impact très faible, le sel ne compte pas', () {
    final carbon =
        calculator.evaluate(['2 carottes', '1 courgette', '1 pincée de sel'])!;
    expect(carbon.grade, CarbonGrade.a);
    expect(carbon.coverage, 1);
    // (200 g × 0,41 + 200 g × 0,59) / 400 g
    expect(carbon.intensity, closeTo(0.50, 0.01));
  });

  test('plat de bœuf : impact très élevé', () {
    final carbon =
        calculator.evaluate(['1.5 kg de boeuf macreuse', '2 carottes'])!;
    expect(carbon.grade, CarbonGrade.e);
    expect(carbon.intensityLabel, endsWith('kg CO2e/kg'));
  });

  test(
      'détail par étape : la somme vaut le total, l\'agriculture domine le bœuf',
      () {
    final carbon =
        calculator.evaluate(['1.5 kg de boeuf macreuse', '2 carottes'])!;
    expect(carbon.stages, hasLength(CarbonStage.values.length));
    expect(
        carbon.stages.reduce((a, b) => a + b), closeTo(carbon.intensity, 0.01));
    expect(carbon.share(CarbonStage.agriculture), greaterThan(0.9));
    expect(carbon.share(CarbonStage.transport), greaterThan(0));
  });

  test('produits au détail ADEME incohérent : répartition d\'un substitut', () {
    final carbon = calculator.evaluate(['2 navets'])!;
    expect(
        carbon.stages.reduce((a, b) => a + b), closeTo(carbon.intensity, 0.01));
    expect(carbon.share(CarbonStage.transformation), lessThan(0.5));
  });

  test('une ligne absente de la base est classée par les règles', () {
    final beef = calculator.analyse('3,5 kg de joue de bœuf bien persillée')!;
    expect(beef.code, '6202');
    expect(beef.grams, 3500);
    final spoon = calculator.analyse('2 cuillères à café de curcuma bio')!;
    expect(spoon.code, '11089');
    expect(spoon.grams, 10);
    expect(
        calculator
            .analyse('1 litre de bouillon de légumes maison')!
            .isNegligible,
        isTrue);
    expect(calculator.analyse('un ingrédient mystère'), isNull);
  });

  test('trop d\'ingrédients inconnus : pas d\'estimation', () {
    expect(
      calculator.evaluate(['relish', '1 sachet de mloukhia', '2 carottes']),
      isNull,
    );
    expect(calculator.evaluate(['1 pincée de sel']), isNull);
  });

  testWidgets('la carte affiche la classe carbone', (tester) async {
    CarbonCalculator.instance = calculator;
    addTearDown(() => CarbonCalculator.instance = CarbonCalculator.empty());

    final recipe = RecipeDisplayModel.fromPreview(
      RecettePreview(
        recetteId: 'r1',
        titre: 'Bœuf carottes',
        photo: '',
        dureeMinute: 120,
        tempsBinId: 1,
        ingredients: const ['1.5 kg de boeuf macreuse', '2 carottes'],
      ),
      const {},
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 220,
            height: 220,
            child: RecipeCard(recipe: recipe, onToggleFavorite: () {}),
          ),
        ),
      ),
    ));
    expect(find.text('CO₂'), findsOneWidget);
    expect(find.text('E'), findsOneWidget);
  });

  testWidgets('l\'encart de la page recette affiche l\'estimation ou « - »',
      (tester) async {
    Future<void> pump(RecipeCarbon? carbon) => tester.pumpWidget(MaterialApp(
          home: Scaffold(body: CarbonFootprintCard(carbon: carbon)),
        ));

    await pump(null);
    expect(find.text('-'), findsOneWidget);
    expect(find.text('Estimation indisponible'), findsOneWidget);

    await pump(const RecipeCarbon(intensity: 2.4, coverage: 1));
    expect(find.text('2,4 kg CO2e'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    expect(find.text('Faible · estimation Agribalyse'), findsOneWidget);
    expect(find.text('Détail par étape'), findsNothing);

    await pump(const RecipeCarbon(
      intensity: 2,
      coverage: 1,
      stages: [1.5, 0.1, 0.1, 0.2, 0.004, 0.096],
    ));
    expect(find.text('Détail par étape'), findsOneWidget);
    expect(find.text('Transport'), findsOneWidget);
    expect(find.text('0,20 kg'), findsOneWidget);
    expect(find.text('10 %'), findsOneWidget);
    expect(find.text('75 %'), findsOneWidget);
    expect(find.text('< 1 %'), findsOneWidget);
  });
}
