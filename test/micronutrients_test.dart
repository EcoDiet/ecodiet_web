import 'dart:convert';
import 'dart:io';

import 'package:eco_diet_v0/pages/recipe_infos/micronutrient_card.dart';
import 'package:eco_diet_v0/services/carbon_calculator.dart';
import 'package:eco_diet_v0/services/micronutrients.dart';
import 'package:eco_diet_v0/services/nutrition_calculator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final carbon = CarbonCalculator.fromJson(
    jsonDecode(File('assets/data/carbone.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final nutrition = NutritionCalculator.fromJson(
    jsonDecode(File('assets/data/nutrition.json').readAsStringSync())
        as Map<String, dynamic>,
  );

  group('repères européens', () {
    test('« source de » dès 15 % de la VNR pour 100 g, « riche en » dès 30 %',
        () {
      // VNR du fer : 14 mg.
      expect(MicronutrientLevel.of(Micronutrient.fer, 4.2),
          MicronutrientLevel.rich);
      expect(MicronutrientLevel.of(Micronutrient.fer, 2.1),
          MicronutrientLevel.source);
      expect(MicronutrientLevel.of(Micronutrient.fer, 2.0), isNull);
    });

    test('libellés, avec élision devant une voyelle', () {
      String text(Micronutrient n, MicronutrientLevel l) =>
          MicronutrientHighlight(n, l, 0).text;
      expect(text(Micronutrient.fer, MicronutrientLevel.rich), 'Riche en fer');
      expect(
          text(Micronutrient.iode, MicronutrientLevel.source), "Source d'iode");
      expect(text(Micronutrient.calcium, MicronutrientLevel.source),
          'Source de calcium');
      expect(text(Micronutrient.vitamineC, MicronutrientLevel.rich),
          'Riche en vitamine C');
    });

    test('les « riche en » d\'abord, puis du plus fort au plus faible', () {
      final list = micronutrientHighlights({
        Micronutrient.calcium: 200, // 25 % : source
        Micronutrient.fer: 7, // 50 % : riche
        Micronutrient.zinc: 1.6, // 16 % : source
        Micronutrient.vitamineC: 40, // 50 % : riche
        Micronutrient.iode: 10, // 7 % : rien
      });
      expect(list.map((h) => h.nutrient), [
        Micronutrient.fer,
        Micronutrient.vitamineC,
        Micronutrient.calcium,
        Micronutrient.zinc,
      ]);
    });

    test('chaque clé de nutrition.json est connue de l\'appli', () {
      final produits =
          (jsonDecode(File('assets/data/nutrition.json').readAsStringSync())
              as Map<String, dynamic>)['produits'] as Map<String, dynamic>;
      for (final p in produits.values) {
        for (final key in (p['micro'] as Map<String, dynamic>).keys) {
          expect(Micronutrient.fromKey(key), isNotNull, reason: key);
        }
      }
    });
  });

  group('calcul pour une recette', () {
    final farine = carbon.analyse('900 g de farine')!.code!;
    final sucre = carbon.analyse('100 g de sucre')!.code!;
    // Fer connu pour la farine, inconnu (absent) pour le sucre.
    final fake = NutritionCalculator.fromJson({
      'produits': {
        farine: {
          'kj': 1500,
          'micro': {'fer': 1.4, 'calcium': 20}
        },
        sucre: {
          'kj': 1700,
          'micro': {'calcium': 1}
        },
      },
      'extras': <dynamic>[],
      'plafonds': <String, dynamic>{},
    });

    test('un ingrédient sans donnée compte 0, si 90 % de la masse est connue',
        () {
      final n =
          fake.evaluate(['900 g de farine', '100 g de sucre'], carbon: carbon)!;
      // 900 g × 1,4 mg / 100 g = 12,6 mg pour 1 000 g.
      expect(n.micro100g[Micronutrient.fer], closeTo(1.26, 1e-9));
      expect(n.micro100g[Micronutrient.calcium], closeTo(18.1, 1e-9));
      expect(n.microPerPortion(4)[Micronutrient.fer], closeTo(3.15, 1e-9));
    });

    test('pas de valeur si moins de 90 % de la masse est connue', () {
      final n =
          fake.evaluate(['800 g de farine', '200 g de sucre'], carbon: carbon)!;
      expect(n.micro100g.containsKey(Micronutrient.fer), isFalse);
      expect(n.micro100g.containsKey(Micronutrient.calcium), isTrue);
    });

    test('aliments peu mesurés par Ciqual : complétés par un aliment proche',
        () {
      // Ciqual n'a mesuré aucune vitamine pour le coulis de tomate, le jambon
      // cuit « choix » ni la cuisse de canard : sans complément, ces
      // recettes n'avaient presque aucune estimation.
      for (final lines in [
        ['500 g de coulis de tomate', '200 g de pâtes'],
        ['4 tranches de jambon cuit', '200 g de pâtes'],
        ['4 cuisses de canard'],
      ]) {
        final n = nutrition.evaluate(lines, carbon: carbon)!;
        expect(n.micro100g.length, Micronutrient.values.length,
            reason: lines.join(', '));
      }
    });

    test('vraies données Ciqual : des lentilles sont riches en fer', () {
      final n = nutrition.evaluate(['200 g de lentilles'], carbon: carbon)!;
      final fer =
          n.microHighlights.firstWhere((h) => h.nutrient == Micronutrient.fer);
      expect(fer.level, MicronutrientLevel.rich);
    });
  });

  group('carte de la fiche', () {
    RecipeNutrition sample() => const RecipeNutrition(
          per100g: NutritionFacts(),
          totalGrams: 400,
          fruitVegPercent: 0,
          coverage: 1,
          micro100g: {
            Micronutrient.fer: 5, // 36 % : riche
            Micronutrient.calcium: 150, // 19 % : source
            Micronutrient.vitamineC: 1, // 1 % : rien
          },
        );

    Future<void> pump(WidgetTester tester, RecipeNutrition? n) =>
        tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: MicronutrientCard(nutrition: n, portions: 2),
            ),
          ),
        ));

    testWidgets('repères visibles, détail par portion en dépliant',
        (tester) async {
      await pump(tester, sample());
      expect(find.text('2 apports notables pour 100 g'), findsOneWidget);
      expect(find.text('Riche en fer'), findsOneWidget);
      expect(find.text('Source de calcium'), findsOneWidget);
      expect(find.textContaining('Une portion apporte'), findsNothing);

      await tester.tap(find.text('Vitamines et minéraux'));
      await tester.pump();
      expect(find.textContaining('Une portion apporte'), findsOneWidget);
      // 5 mg pour 100 g × 400 g / 2 portions = 10 mg, 71 % de 14 mg.
      expect(find.text('10 mg · 71 %'), findsOneWidget);
      expect(find.textContaining('Pas assez de données pour'), findsOneWidget);
    });

    testWidgets('sans estimation', (tester) async {
      await pump(tester, null);
      expect(find.text('Estimation indisponible'), findsOneWidget);
    });
  });

  test('montants et pourcentages à la française', () {
    expect(formatMicroAmount(320.4), '320');
    expect(formatMicroAmount(3.24), '3,2');
    expect(formatMicroAmount(0.456), '0,46');
    expect(formatMicroAmount(0.004), '< 0,01');
    expect(formatMicroAmount(0), '0');
    expect(formatPercent(0.4), '< 1 %');
    expect(formatPercent(23.4), '23 %');
  });
}
