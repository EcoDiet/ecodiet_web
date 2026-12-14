import 'package:eco_diet_v0/rules/ingredient_display.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('nettoyage des ingrédients', () {
    test('quantités, unités, articles et précisions retirés', () {
      const cases = {
        '"2 cuillères à café d huile dolive"': "Huile d'olive",
        '1 cuillère à soupe d huile de tournesol': 'Huile de tournesol',
        '350 g de poulet coupé en dés': 'Poulet',
        '"1 gousse d ail finement hachées"': "Ail",
        '4 gousses d ail': 'Ail',
        '100 g de pois chiches en conserve': 'Pois chiches',
        '1 boîte de tomates pelées (on garde le jus aussi)': 'Tomates',
        '"5 tranches de pain d épices (si possible maison)"': "Pain d'épices",
        '1 pot de crème fraîche épaisse': 'Crème fraîche épaisse',
        '2 cuillères à soupe de noix pilées': 'Noix',
        'noix': 'Noix',
        'feuille de menthe': 'Menthe',
        '"1 rôti de veau denviron 1 kg"': 'Rôti de veau',
        '10 cl de vinaigre blanc': 'Vinaigre blanc',
        '4 pincées de curry': 'Curry',
        '1 l de bouillon de volaille': 'Bouillon de volaille',
        '4 tomates bien mûres': 'Tomates',
      };
      cases.forEach((raw, expected) {
        expect(ingredientDisplayName(raw), expected, reason: raw);
      });
    });

    test('ligne complète de la fiche : quantité gardée, apostrophes rétablies',
        () {
      expect(ingredientLine('"2 cuillères à café d huile dolive"'),
          "2 cuillères à café d'huile d'olive");
      expect(ingredientLine('350 g de poulet coupé en dés'),
          '350 g de poulet coupé en dés');
      expect(ingredientLine('(fraîches ou en boîte'), '');
      expect(ingredientLine('8 kg'), '');
      expect(ingredientLine('100 g de coulis (maison'),
          '100 g de coulis (maison)');
    });

    test('lignes de la fiche sans fragments ni doublons', () {
      expect(
          recipeIngredientLines(
              ['3 tomates', 'si possible)', '3 tomates', 'sel']),
          ['3 tomates', 'Sel']);
    });

    test('swipe et fiche : même texte (apostrophes, décimales, encodage)', () {
      expect(
          recipeIngredientLines(
              ['2 cuillères à café d huile dolive', '1.5 l de lait', 'crÃ¨me']),
          ["2 cuillères à café d'huile d'olive", '1,5 l de lait', 'Crème']);
    });

    test('fiche : apostrophe remise pour arachide, argan et huîtres', () {
      expect(
          recipeIngredientLines(
              ['1 c. à soupe dhuile darachide', 'huile dargan', '6 dhuîtres']),
          ["1 c. à soupe d'huile d'arachide", "Huile d'argan", "6 d'huîtres"]);
    });

    test('rien d exploitable : chaîne vide', () {
      expect(ingredientDisplayName('8 kg'), '');
      expect(ingredientDisplayName('  '), '');
    });

    test('la clé ignore accents, pluriels et quantités', () {
      expect(ingredientKey('4 gousses d ail'),
          ingredientKey('1 gousse d ail hachée'));
      expect(ingredientKey('3 tomates'), 'tomate');
      expect(ingredientKey('Crème fraîche'), 'creme fraiche');
      expect(ingredientKey('pois chiches'), 'pois chiche');
      expect(ingredientKey('2 poireaux'), 'poireau');
    });
  });
}
