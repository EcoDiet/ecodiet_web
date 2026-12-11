import 'dart:convert';
import 'dart:io';

import 'package:eco_diet_v0/services/carbon_calculator.dart';
import 'package:eco_diet_v0/services/nutrition_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Les vrais fichiers embarqués : vérifie aussi qu'ils restent lisibles.
  final carbon = CarbonCalculator.fromJson(
    jsonDecode(File('assets/data/carbone.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final nutrition = NutritionCalculator.fromJson(
    jsonDecode(File('assets/data/nutrition.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  RecipeNutrition? evaluate(List<String> lines) =>
      nutrition.evaluate(lines, carbon: carbon);
  IngredientNutrition? analyse(String line) =>
      nutrition.analyse(line, carbon: carbon);

  test('chaque produit reconnu par le score carbone a ses valeurs', () {
    final carbone = jsonDecode(File('assets/data/carbone.json').readAsStringSync())
        as Map<String, dynamic>;
    final valeurs = jsonDecode(File('assets/data/nutrition.json').readAsStringSync())
        as Map<String, dynamic>;
    final produits = valeurs['produits'] as Map<String, dynamic>;
    for (final code in (carbone['produits'] as Map<String, dynamic>).keys) {
      expect(produits.containsKey(code), isTrue, reason: code);
    }
  });

  group('barème Nutri-Score 2023 (aliments en général)', () {
    test('points pour 100 g', () {
      final s = HealthScore.of(
        const NutritionFacts(
          kj: 1000, // > 335, > 670 : 2
          sugars: 10, // > 3,4, > 6,8 : 2 (10 n'est pas > 10)
          saturatedFat: 3, // > 1, > 2 : 2
          salt: 1.0, // > 0,2 … > 0,8 : 4
          proteins: 8, // > 2,4, > 4,8, > 7,2 : 3
          fiber: 3.5, // > 3,0 : 1
        ),
        50, // > 40 % : 1
      );
      expect(
          [s.energyPoints, s.sugarPoints, s.saturatedFatPoints, s.saltPoints],
          [2, 2, 2, 4]);
      expect([s.proteinPoints, s.fiberPoints, s.fruitVegPoints], [3, 1, 1]);
      expect(s.proteinsCounted, isTrue);
      expect(s.value, 10 - 5);
      expect(s.grade, HealthGrade.c);
    });

    test('seuils des classes', () {
      expect(HealthGrade.of(-3), HealthGrade.a);
      expect(HealthGrade.of(0), HealthGrade.a);
      expect(HealthGrade.of(1), HealthGrade.b);
      expect(HealthGrade.of(2), HealthGrade.b);
      expect(HealthGrade.of(3), HealthGrade.c);
      expect(HealthGrade.of(10), HealthGrade.c);
      expect(HealthGrade.of(11), HealthGrade.d);
      expect(HealthGrade.of(18), HealthGrade.d);
      expect(HealthGrade.of(19), HealthGrade.e);
    });

    test('plat trop riche : les protéines ne rattrapent rien', () {
      final s = HealthScore.of(
        const NutritionFacts(kj: 1500, saturatedFat: 8, salt: 1.5, proteins: 20),
        0,
      );
      expect(s.negativePoints, greaterThanOrEqualTo(11));
      expect(s.proteinsCounted, isFalse);
      expect(s.value, s.negativePoints);
    });

    test('valeurs pile sur un seuil : pas de point', () {
      final s = HealthScore.of(
          const NutritionFacts(kj: 335, salt: 0.6, proteins: 2.4), 40);
      expect([s.energyPoints, s.saltPoints, s.proteinPoints, s.fruitVegPoints],
          [0, 2, 0, 0]);
    });
  });

  group('sel et bouillons', () {
    test('le sel compte, avec ou sans quantité', () {
      expect(analyse('1 pincée de sel')!.grams, 1);
      expect(analyse('1 ou 2 pincées de sel')!.grams, 1.5);
      expect(analyse('1 cuillère à café de sel')!.grams, 5);
      expect(analyse('sel')!.grams, 2);
      expect(analyse('sel, poivre')!.code, '11058');
      // L'eau des pâtes, qu'on jette : plafonné.
      expect(analyse('2 cuillères à soupe de gros sel')!.grams, 5);
    });

    test('bouillon en cube ou en volume', () {
      final cube = analyse('1 cube de bouillon de volaille')!;
      expect(cube.code, '11174');
      expect(cube.grams, 10);
      final liquide = analyse('50 cl de bouillon de légumes')!;
      expect(liquide.code, '11041');
      expect(liquide.grams, closeTo(10, 1e-9));
      expect(analyse('1 l de bouillon')!.code, '11001');
      expect(analyse('2 cuillères à soupe de fond de veau')!.code, '11001');
    });

    test('sauces et morue : valeurs proches du produit réel', () {
      expect(analyse('10 cl de sauce worcestershire')!.code, '11008');
      expect(analyse('2 cuillères à soupe de sauce d\'huître')!.code, '11216');
      expect(analyse('2 cuillères à soupe de sauce soja')!.code, '11104');
      // La morue salée se dessale avant cuisson : morue cuite (26024), pas sèche.
      expect(analyse('500 g de morue salée')!.code, '26098-26024');
    });

    test("ni l'eau ni un fond de tarte ne sont du bouillon", () {
      expect(analyse('20 cl d\'eau')!.isNone, isTrue);
      expect(analyse('1 fond de tarte')?.code, isNot('11001'));
    });
  });

  group('poids écrits dans la ligne', () {
    test('le poids écrit remplace le poids moyen de la pièce', () {
      // L'os est retiré, et le poids d'un morceau vient de la table.
      expect(analyse('1 cuisse de dinde d\'environ 700g')!.grams,
          closeTo(490, 0.01));
      expect(analyse('4 cuisses de lapin')!.grams, closeTo(780, 0.01));
      expect(analyse('1 filet mignon de porc pour 4 personnes (800 g)')!.grams,
          800);
      expect(analyse('3 oeufs de 60 g')!.grams, 180);
      // Une unité en tête de ligne reste la référence.
      expect(analyse('200 g de lardons')!.grams, 200);
    });

    test('viande au poids inconnu : pas de note', () {
      expect(
          evaluate([
            '1 queue de porc',
            '2 carottes',
            '1 oignon',
            '1 courgette',
            '2 navets',
          ]),
          isNull);
    });

    test('ingrédient principal inconnu mais pesé : pas de note', () {
      // (Le rosbif, exemple d'origine, est désormais reconnu.)
      expect(
          evaluate(
              ['1 rôti d\'autruche d\'1 kg', '40 g de beurre', 'sel', 'poivre']),
          isNull);
    });
  });

  group('recettes', () {
    test('soupe de légumes : très bonne note', () {
      final n = evaluate([
        '500 g de carottes',
        '2 poireaux',
        '3 pommes de terre',
        '1 oignon',
        '1 l d\'eau',
        '1 cube de bouillon de légumes',
      ])!;
      expect(n.fruitVegPercent, greaterThan(60));
      expect(n.grade, HealthGrade.a);
    });

    test('ratatouille à l\'huile d\'olive : bonne note', () {
      final n = evaluate([
        '2 courgettes',
        '1 aubergine',
        '4 tomates',
        '1 poivron',
        '1 oignon',
        '3 cuillères à soupe d\'huile d\'olive',
        '1 pincée de sel',
      ])!;
      expect(n.fruitVegPercent, greaterThan(80));
      expect(n.grade.index, lessThanOrEqualTo(HealthGrade.b.index));
    });

    test('fondant au chocolat : mauvaise note', () {
      final n = evaluate([
        '200 g de chocolat noir',
        '150 g de beurre',
        '150 g de sucre',
        '4 oeufs',
        '50 g de farine',
      ])!;
      expect(n.per100g.sugars, greaterThan(25));
      expect(n.grade, HealthGrade.e);
    });

    test('valeurs par portion', () {
      final n = evaluate(['400 g de pâtes', '200 g de lardons', '20 cl de crème fraîche'])!;
      final portion = n.perPortion(4);
      expect(portion.kcal * 4, closeTo(n.total.kcal, 1e-6));
      expect(n.totalGrams, greaterThan(700));
      expect(portion.kcal, inInclusiveRange(400, 1200));
    });

    test('trop de lignes inconnues : pas de note', () {
      expect(evaluate(['200 g de tomates', '3 zorglubs']), isNull);
      expect(evaluate(['sel', 'eau']), isNotNull); // 2 g de sel : rien d'autre
    });
  });
}
