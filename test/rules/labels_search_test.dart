import 'package:eco_diet_v0/models/recipe_display.dart';
import 'package:eco_diet_v0/models/recipe_filters.dart';
import 'package:eco_diet_v0/rules/filter_labels.dart';
import 'package:eco_diet_v0/rules/recipe_filtering.dart';
import 'package:eco_diet_v0/rules/recipe_text.dart';
import 'package:eco_diet_v0/utils/text_labels.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/lines.dart';

RecipeDisplayModel _recipe(String title,
        {String ingredients = '', String category = 'plat principal'}) =>
    RecipeDisplayModel(
      id: title,
      title: title,
      category: category,
      ingredients: lines(ingredients),
    );

void main() {
  test('la recherche ignore les accents et les majuscules', () {
    final spinach = _recipe('Épinards crémeux');
    expect(matchesSearch(spinach, 'epinard'), isTrue);
    expect(matchesSearch(spinach, 'épinard'), isTrue);
    expect(matchesSearch(spinach, 'EPINARDS CREMEUX'), isTrue);
    expect(
        matchesSearch(
            _recipe('Velouté', ingredients: 'Crème fraîche'), 'creme fraiche'),
        isTrue);
    expect(matchesSearch(spinach, 'poireau'), isFalse);
  });

  test('types de plat affichés en français', () {
    expect(typeDisplayLabel('entree'), 'Entrée');
    expect(typeDisplayLabel('petit_dejeuner'), 'Petit-déjeuner');
    expect(typeDisplayLabel('Plat_Principal'), 'Plat principal');
    expect(typeDisplayLabel('apperitif'), 'Apéritif');
    expect(typeDisplayLabel('brunch'), 'Brunch');
    // Type absent ou générique : rien plutôt que « recette ».
    expect(typeDisplayLabel('Recette'), '');
    expect(typeDisplayLabel(''), '');
  });

  test('régimes affichés en français', () {
    expect(dietDisplayLabel('vegetarian'), 'Végétarien');
    expect(dietDisplayLabel('pescetarian'), 'Pescétarien');
    expect(dietDisplayLabel('vegan'), 'Végan');
    expect(dietDisplayLabel(' carnivore '), 'Carnivore');
    expect(dietDisplayLabel('Sans gluten'), 'Sans gluten');
    expect(dietDisplayLabel(''), '');
  });

  test('libellé de filtre sans accents, libellé affiché avec accents', () {
    expect(asciiFilterLabel(' "Crème  fraîche" '), 'Creme fraiche');
    expect(displayLabel(' "Crème  fraîche" '), 'Crème fraîche');
  });

  test('withAccents remet les accents des libellés de filtre', () {
    final labels = withAccents(
      ['Amandes emondees', 'Anis etoile', 'Huile d olive', 'Oeuf', 'Riz'],
      ['200 g d\'amandes émondées', 'anis étoilé', 'Amandes émondées'],
    );
    expect(labels, [
      'Amandes émondées',
      'Anis étoilé',
      'Huile d\'olive',
      // Trié comme « oeuf ».
      'Œuf',
      'Riz',
    ]);
  });

  test('un libellé réaccentué filtre comme sa version sans accents', () {
    final recipe = _recipe('Gâteau', ingredients: 'amandes émondées, oeufs');
    for (final label in ['Amandes émondées', 'Œuf']) {
      expect(
          matchesFilters(recipe, RecipeFilters.empty()..ingredients = {label}),
          isTrue,
          reason: label);
    }
    expect(
        matchesFilters(_recipe('Pancakes', category: 'petit dejeuner'),
            RecipeFilters.empty()..diets = {'Petit-déjeuner'}),
        isTrue);
  });

  test('allergènes affichés en français, filtrés comme les codes', () {
    expect(allergenDisplayLabel('fruits_a_coque'), 'Fruits à coque');
    expect(allergenDisplayLabel('celeri'), 'Céleri');
    expect(allergenDisplayLabel('oeuf'), 'Œuf');
    expect(allergenDisplayLabel('gluten'), 'Gluten');
    final recipe = RecipeDisplayModel(
      id: 'tarte',
      title: 'Tarte',
      category: 'dessert',
      ingredients: const [],
      allergens: const ['fruits_a_coque', 'oeuf'],
    );
    for (final label in ['Fruits à coque', 'Œuf']) {
      expect(matchesFilters(recipe, RecipeFilters.empty()..allergens = {label}),
          isFalse,
          reason: label);
    }
    expect(
        matchesFilters(recipe, RecipeFilters.empty()..allergens = {'Céleri'}),
        isTrue);
  });

  test('ingrédient avec ou sans accents : même libellé de filtre', () {
    for (final (accented, plain, label) in [
      ('250 g de pâtes', '250 g de pates', 'Pates'),
      ('300 g de bœuf haché', '300 g de boeuf hache', 'Boeuf'),
      ('3 œufs', '3 oeufs', 'Oeuf'),
      ('1 œuf', '1 oeuf', 'Oeuf'),
      ('gruyère râpé', 'gruyere rape', 'Gruyere'),
      ('20 cl de crème', '20 cl de creme', 'Creme'),
      (
        '2 cuillères à café de maïzena',
        '2 cuilleres a cafe de maizena',
        'Maizena'
      ),
      ('1 pincée de piment émincé', '1 pincee de piment emince', 'Piment'),
    ]) {
      expect(ingredientFilterLabel(accented), label, reason: accented);
      expect(ingredientFilterLabel(plain), label, reason: plain);
    }
  });

  group('ingrédients avec « d\' »', () {
    test('apostrophe perdue par les données remise dans le libellé', () {
      expect(ingredientFilterLabel('huile darachide'), "Huile d'arachide");
      expect(ingredientFilterLabel('1 c. à soupe d huile dargan'),
          "Huile d'argan");
      expect(ingredientFilterLabel("2 c. à soupe d'huile d'arachide"),
          "Huile d'arachide");
    });

    test('« dolive » et « d\'olive » : un seul libellé', () {
      for (final raw in [
        'huile dolive',
        "huile d'olive",
        'huile d’olive',
        "3 cuillères à soupe d'huile d'olive",
        '"2 cuillères à café d huile dolive"',
      ]) {
        expect(ingredientFilterLabel(raw), "Huile d'olive", reason: raw);
      }
    });

    test('filet, gouttes, trait, quelques : des quantités, pas l\'ingrédient',
        () {
      for (final (raw, label) in [
        ("un filet d'huile d'olive", "Huile d'olive"),
        ("1 filet d'huile", 'Huile'),
        ("2 gouttes d'huile de sésame", 'Huile sesame'),
        ('quelques gouttes de tabasco', 'Tabasco'),
        ("1 trait d'huile", 'Huile'),
        ('un filet de vinaigre balsamique', 'Vinaigre balsamique'),
        ('2 filets de merlu', 'Merlu'),
        ('filet de saumon', 'Saumon'),
      ]) {
        expect(ingredientFilterLabel(raw), label, reason: raw);
      }
    });

    test('ingrédient connu après « d\' » : son libellé habituel', () {
      expect(ingredientFilterLabel("2 c. à soupe d'oignons hachés"), 'Oignon');
      expect(ingredientFilterLabel("1 pincée d'ail"), 'Ail');
      expect(
          ingredientFilterLabel("un trait d'huile d'olive"), "Huile d'olive");
    });

    test('article « l\' » et litre : pas dans le libellé', () {
      expect(ingredientFilterLabel('lhuile'), 'Huile');
      expect(ingredientFilterLabel('1 l huile'), 'Huile');
    });

    test('un libellé redonne le même libellé (choix d\'un filtre)', () {
      for (final raw in [
        'huile darachide',
        "filet d'huile",
        'huile dolive',
        '200 g de tomates',
        'Amandes émondées',
      ]) {
        final label = ingredientFilterLabel(raw);
        expect(ingredientFilterLabel(label), label, reason: raw);
      }
    });

    test('le filtre « Huile d\'olive » trouve les deux écritures', () {
      final filters = RecipeFilters.empty()..ingredients = {"Huile d'olive"};
      for (final raw in ['huile dolive', "huile d'olive"]) {
        expect(matchesFilters(_recipe(raw, ingredients: raw), filters), isTrue,
            reason: raw);
      }
    });
  });

  test('les mentions « option » ne deviennent pas des ingrédients', () {
    expect(ingredientFilterLabel('Arachide (option)'), 'Arachide');
    expect(ingredientFilterLabel('Coriandre facultatif'), 'Coriandre');
  });
}
