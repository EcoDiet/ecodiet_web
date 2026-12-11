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

  test('viande au poids inconnu : aucune estimation', () {
    expect(
        calculator.evaluate([
          '1 queue de porc',
          '2 carottes',
          '1 oignon',
          '1 courgette',
          '2 navets',
        ]),
        isNull);
  });

  test('CO2 total et par portion, sur le poids avec os', () {
    final carbon = calculator.evaluate(['4 cuisses de lapin'])!;
    expect(carbon.totalKg, closeTo(0.9 * 5.2217, 0.001));
    expect(carbon.perPortion(4), closeTo(0.9 * 5.2217 / 4, 0.001));
    expect(carbon.perPortion(null), isNull);
    expect(carbon.perPortion(0), isNull);
    expect(const RecipeCarbon(intensity: 2, coverage: 1).perPortion(4), isNull);
  });

  test('une ligne absente de la base est classée par les règles', () {
    final beef = calculator.analyse('3,5 kg de joue de bœuf bien persillée')!;
    expect(beef.code, '6140');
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

  test('aliments ajoutés au catalogue des règles', () {
    // Avant, ces lignes étaient inconnues : « Poutine typiquement québécoise »
    // (3 ingrédients dont le gouda) n'avait aucune estimation.
    expect(calculator.analyse('30 g de gouda')!.code, '12736');
    expect(calculator.analyse('2 reblochons')!.code, '12045');
    expect(calculator.analyse('4 soles')!.code, '26058');
    expect(calculator.analyse('500 g de pruneau')!.code, '13042');
    expect(calculator.analyse('50 g de cacahuètes')!.code, '15001');
    expect(calculator.analyse('1 pot de pâte darachide')!.code, '15202');
    // L'huile d'arachide reste une huile.
    expect(calculator.analyse("2 cuillères à soupe d'huile d'arachide")!.code,
        '17040');
    // Apostrophe perdue dans une partie du catalogue.
    expect(calculator.analyse('"1 mont dor"')!.code, '12001');
    expect(calculator.analyse('coeur dartichaut')!.code, '20052');
    expect(calculator.analyse('1 langue de bœuf de 1.5 kg')!.code, '40202');
  });

  test('ni le bouquet garni ni l\'écorce d\'orange séchée ne se mangent', () {
    expect(calculator.analyse('1 bouquet garni')!.isNegligible, isTrue);
    expect(calculator.analyse('2 bouquets garnis')!.isNegligible, isTrue);
    expect(calculator.analyse('0.25 orange séchée')!.isNegligible, isTrue);
    expect(calculator.analyse('2 bouillons')!.isNegligible, isTrue);
    expect(calculator.analyse('1 orange')!.code, '13034');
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
            child: RecipeCard(recipe: recipe),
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

    expect(find.byIcon(Icons.expand_more), findsNothing);

    await pump(const RecipeCarbon(
      intensity: 2,
      coverage: 1,
      stages: [1.5, 0.1, 0.1, 0.2, 0.004, 0.096],
    ));
    // Replié au départ, comme le score santé : un appui déplie le détail.
    expect(find.text('Détail par étape'), findsNothing);
    await tester.tap(find.text('Impact carbone'));
    await tester.pump();
    expect(find.byIcon(Icons.expand_less), findsOneWidget);
    expect(find.text('Détail par étape'), findsOneWidget);
    expect(find.text('Transport'), findsOneWidget);
    expect(find.text('0,20 kg'), findsOneWidget);
    expect(find.text('10 %'), findsOneWidget);
    expect(find.text('75 %'), findsOneWidget);
    expect(find.text('< 1 %'), findsOneWidget);

    // Un second appui le replie.
    await tester.tap(find.text('Impact carbone'));
    await tester.pump();
    expect(find.text('Détail par étape'), findsNothing);
  });

  testWidgets('la carte affiche le CO2 par portion, ou de la recette entière',
      (tester) async {
    Future<void> pump(RecipeCarbon carbon, int? portions) =>
        tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: CarbonFootprintCard(carbon: carbon, portions: portions)),
        ));
    const carbon = RecipeCarbon(intensity: 2.4, coverage: 1, totalKg: 3.4);

    await pump(carbon, 4);
    expect(find.text('Émissions de CO2 : 850 g par portion'), findsOneWidget);
    await pump(carbon, 2);
    expect(find.text('Émissions de CO2 : 1,7 kg par portion'), findsOneWidget);
    await pump(carbon, null);
    expect(find.text('Émissions de CO2 : 3,4 kg pour toute la recette'), findsOneWidget);
    // 999,6 g : pas « 1000 g ».
    await pump(
        const RecipeCarbon(intensity: 2, coverage: 1, totalKg: 0.9996), null);
    expect(find.text('Émissions de CO2 : 1,0 kg pour toute la recette'), findsOneWidget);

    await pump(const RecipeCarbon(intensity: 2.4, coverage: 1), 4);
    expect(find.textContaining('Par portion'), findsNothing);
    expect(find.textContaining('Émissions de CO2'), findsNothing);
  });
}
