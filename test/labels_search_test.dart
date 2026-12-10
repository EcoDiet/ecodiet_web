import 'package:eco_diet_v0/pages/home/home_models.dart';
import 'package:eco_diet_v0/pages/home/recipe_filtering.dart';
import 'package:eco_diet_v0/utils/text_labels.dart';
import 'package:flutter_test/flutter_test.dart';

RecipeDisplayModel _recipe(String title,
        {String ingredients = '', String category = 'plat principal'}) =>
    RecipeDisplayModel(
      id: title,
      title: title,
      category: category,
      ingredients: ingredients,
      utensils: '',
      allergens: '',
      duration: '',
    );

void main() {
  test('la recherche ignore les accents et les majuscules', () {
    final epinards = _recipe('Épinards crémeux');
    expect(matchesSearch(epinards, 'epinard'), isTrue);
    expect(matchesSearch(epinards, 'épinard'), isTrue);
    expect(matchesSearch(epinards, 'EPINARDS CREMEUX'), isTrue);
    expect(
        matchesSearch(
            _recipe('Velouté', ingredients: 'Crème fraîche'), 'creme fraiche'),
        isTrue);
    expect(matchesSearch(epinards, 'poireau'), isFalse);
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
      ingredients: '',
      utensils: '',
      allergens: 'fruits_a_coque, oeuf',
      duration: '',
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

  test('les mentions « option » ne deviennent pas des ingrédients', () {
    expect(ingredientFilterLabel('Arachide (option)'), 'Arachide');
    expect(ingredientFilterLabel('Coriandre facultatif'), 'Coriandre');
  });
}
