import 'package:eco_diet_v0/models/recipe_display.dart';
import 'package:eco_diet_v0/models/recipe_filters.dart';
import 'package:eco_diet_v0/models/user.dart' show UserPreferences;
import 'package:eco_diet_v0/pages/create_account/onboarding_options.dart';
import 'package:eco_diet_v0/rules/recipe_filtering.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_test/flutter_test.dart';

import '../helpers/lines.dart';

RecipeDisplayModel _r(String ingredients, {String allergens = ''}) =>
    RecipeDisplayModel(
      id: ingredients,
      title: 'Recette',
      category: 'plat',
      ingredients: lines(ingredients),
      allergens: lines(allergens),
    );

/// Vrai si le filtre « Sans ces allergènes » garde la recette.
bool kept(String ingredients, String allergen, {String tags = ''}) =>
    matchesFilters(_r(ingredients, allergens: tags),
        RecipeFilters.empty()..allergens = {allergen});

/// Vrai si le profil (allergies de l'inscription) garde la recette.
bool allowed(String ingredients, String allergy) => isRecipeAllowed(
      _r(ingredients),
      SwipeConstraints(blockedKeywords: allergyKeywords([allergy])),
    );

void main() {
  // Les 13 allergènes de la base (`dim_allergene.libelle`), tels que la vue
  // du catalogue les renvoie, et leur libellé dans le panneau de filtres.
  const dbAllergens = {
    'arachide': 'Arachide',
    'celeri': 'Céleri',
    'crustaces': 'Crustacés',
    'fruits_a_coque': 'Fruits à coque',
    'gluten': 'Gluten',
    'lactose': 'Lactose',
    'mollusques': 'Mollusques',
    'moutarde': 'Moutarde',
    'oeuf': 'Œuf',
    'poisson': 'Poisson',
    'sesame': 'Sésame',
    'soja': 'Soja',
    'sulfites': 'Sulfites',
  };

  group('une seule liste d\'allergènes', () {
    test('chacun des 13 allergènes de la base est connu', () {
      for (final label in [...dbAllergens.keys, ...dbAllergens.values]) {
        expect(isKnownAllergen(label), isTrue, reason: label);
      }
    });

    test('les choix de l\'inscription et du filtre de secours sont connus', () {
      for (final o in allergyOptions) {
        expect(isKnownAllergen(o.value), isTrue, reason: o.value);
      }
      for (final label in fallbackAllergens) {
        expect(isKnownAllergen(label), isTrue, reason: label);
      }
    });

    test('l\'inscription et le profil proposent les 13, une fois chacun', () {
      expect(allergyOptions.length, dbAllergens.length);
      for (final code in dbAllergens.keys) {
        final matching = allergyOptions.where((o) =>
            setEquals(allergyKeywords([o.value]), allergyKeywords([code])));
        expect(matching.length, 1, reason: code);
      }
    });

    test('l\'étiquette de la base suffit à exclure la recette', () {
      dbAllergens.forEach((code, label) {
        expect(kept('riz', label, tags: code), isFalse, reason: label);
      });
    });
  });

  group('allergènes reconnus dans les ingrédients, sans étiquette', () {
    test('Poisson', () {
      for (final i in ['2 pavés de saumon', '1 boîte de thon', '4 soles']) {
        expect(kept(i, 'Poisson'), isFalse, reason: i);
      }
      expect(kept('riz, courgettes', 'Poisson'), isTrue);
    });

    test('Crustacés et Mollusques', () {
      expect(kept('200 g de crevettes', 'Crustacés'), isFalse);
      expect(kept('1 kg de moules', 'Mollusques'), isFalse);
      expect(kept('calamars', 'Mollusques'), isFalse);
      // Une moule n'est pas un crustacé.
      expect(kept('1 kg de moules', 'Crustacés'), isTrue);
    });

    test('Sésame, Céleri, Moutarde, Sulfites', () {
      expect(kept('graines de sésame', 'Sésame'), isFalse);
      expect(kept('2 c. à s. de tahini', 'Sésame'), isFalse);
      expect(kept('1 branche de céleri', 'Céleri'), isFalse);
      expect(kept('1 c. à c. de moutarde', 'Moutarde'), isFalse);
      expect(kept('10 cl de vin blanc', 'Sulfites'), isFalse);
      expect(kept('vinaigre de cidre', 'Sulfites'), isFalse);
    });

    test('« Fruits de mer » de l\'inscription : crustacés et mollusques', () {
      expect(allowed('crevettes', 'seafood'), isFalse);
      expect(allowed('moules', 'seafood'), isFalse);
      expect(allowed('pavé de saumon', 'seafood'), isTrue);
    });
  });

  group('pas de faux positif sur un morceau de mot', () {
    test('semoule n\'est pas une moule', () {
      expect(kept('250 g de semoule', 'Mollusques'), isTrue);
      expect(allowed('250 g de semoule', 'seafood'), isTrue);
    });

    test('bœuf n\'est pas un œuf', () {
      expect(kept('500 g de bœuf', 'Œuf'), isTrue);
      expect(allowed('500 g de bœuf', 'eggs'), isTrue);
    });

    test('blettes et crème double : pas de blé', () {
      for (final i in ['1 botte de blettes', '20 cl de crème double']) {
        expect(allowed(i, 'gluten'), isTrue, reason: i);
      }
    });

    test('laitue et chevreuil : pas de lactose', () {
      expect(allowed('1 laitue', 'lactose'), isTrue);
      expect(allowed('1 kg de chevreuil', 'lactose'), isTrue);
    });

    test('pluriels et accents reconnus', () {
      expect(allowed('3 œufs', 'eggs'), isFalse);
      expect(allowed('100 g d\'amandes', 'nuts'), isFalse);
      expect(allowed('farine de blé', 'gluten'), isFalse);
      expect(allowed('produits laitiers', 'lactose'), isFalse);
    });
  });

  group('faux amis', () {
    test('le lait végétal n\'est pas du lactose', () {
      expect(allowed('20 cl de lait de coco', 'lactose'), isTrue);
      expect(allowed('lait d\'amande', 'lactose'), isTrue);
    });

    test('mais il garde son propre allergène', () {
      expect(allowed('20 cl de lait de soja', 'soy'), isFalse);
      expect(allowed('lait d\'amande', 'nuts'), isFalse);
      expect(allowed('beurre de cacahuète', 'peanuts'), isFalse);
      expect(allowed('beurre de cacahuète', 'lactose'), isTrue);
    });

    test('noix de coco et de muscade ne sont pas des fruits à coque', () {
      expect(allowed('noix de coco râpée', 'nuts'), isTrue);
      expect(allowed('1 pincée de noix de muscade', 'nuts'), isTrue);
    });
  });

  test('les préférences du profil passent par la même règle', () {
    final c =
        constraintsFromPreferences(const UserPreferences(allergies: {'eggs'}));
    expect(isRecipeAllowed(_r('500 g de bœuf'), c), isTrue);
    expect(isRecipeAllowed(_r('2 œufs'), c), isFalse);
  });

  test('un allergène inconnu reste cherché tel quel', () {
    expect(isKnownAllergen('lupin'), isFalse);
    expect(kept('farine de lupin', 'Lupin'), isFalse);
  });

  group('régime deviné : même liste des poissons', () {
    DietLevel infer(String i) => recipeDietLevel(_r(i));

    test('pluriels reconnus', () {
      expect(infer('4 soles'), DietLevel.pescetarian);
    });

    test('semoule n\'est pas une moule', () {
      expect(infer('250 g de semoule, courgettes'), DietLevel.vegan);
    });
  });
}
