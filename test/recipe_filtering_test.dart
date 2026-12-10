import 'package:eco_diet_v0/models/user.dart' show UserPreference;
import 'package:eco_diet_v0/pages/home/home_models.dart';
import 'package:eco_diet_v0/pages/home/recipe_filtering.dart';
import 'package:eco_diet_v0/services/carbon_calculator.dart';
import 'package:eco_diet_v0/services/season_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

RecipeDisplayModel _recipe({
  String id = '1',
  String title = 'Recette',
  String category = 'plat',
  String ingredients = '',
  String utensils = '',
  String allergens = '',
  String duration = '',
}) {
  return RecipeDisplayModel(
    id: id,
    title: title,
    category: category,
    ingredients: ingredients,
    utensils: utensils,
    allergens: allergens,
    duration: duration,
  );
}

void main() {
  group('normalisation', () {
    test('normalizeAscii retire les accents et ligatures', () {
      expect(normalizeAscii('Bœuf crème brûlée'), 'Boeuf creme brulee');
    });

    test('ingredientFilterLabel canonise les quantités et pluriels', () {
      expect(ingredientFilterLabel('200 g de tomates'), 'Tomate');
      expect(ingredientFilterLabel('2 œufs'), 'Oeuf');
      expect(ingredientFilterLabel('1 sachet de levure'), 'Levure');
    });

    test('parseDurationMinutes lit le premier nombre', () {
      expect(parseDurationMinutes('25 min'), 25);
      expect(parseDurationMinutes(''), isNull);
    });
  });

  group('recherche et filtres', () {
    final curry = _recipe(
      title: 'Curry de lentilles',
      ingredients: 'lentilles, curry, lait de coco',
      utensils: 'Casserole',
      duration: '30 min',
    );
    final poulet = _recipe(
      id: '2',
      title: 'Poulet rôti',
      ingredients: 'poulet, beurre',
      utensils: 'Four',
      allergens: 'Lactose',
      duration: '60 min',
    );

    test('matchesSearch cherche dans titre et ingrédients', () {
      expect(matchesSearch(curry, 'lentilles'), isTrue);
      expect(matchesSearch(curry, 'poulet'), isFalse);
      expect(matchesSearch(curry, ''), isTrue);
    });

    test('filtre ingrédient, ustensile et durée max', () {
      final filters = RecipeFilters.empty()
        ..ingredients.add('Lentilles')
        ..utensils.add('casserole')
        ..maxTimeMinutes = 45;
      expect(matchesFilters(curry, filters), isTrue);
      expect(matchesFilters(poulet, filters), isFalse);
    });

    test('un allergène sélectionné exclut la recette', () {
      final filters = RecipeFilters.empty()..allergens.add('Lactose');
      expect(matchesFilters(poulet, filters), isFalse);
      expect(matchesFilters(curry, filters), isTrue);
    });

    test('régime végétarien exclut la viande', () {
      final filters = RecipeFilters.empty()..diets.add('Végétarien');
      expect(matchesFilters(curry, filters), isTrue);
      expect(matchesFilters(poulet, filters), isFalse);
    });

    test('type de plat ET régime ; dans un groupe, l\'un ou l\'autre', () {
      final lentilles = _recipe(
          id: 'l', category: 'Plat principal', ingredients: 'lentilles, riz');
      final pouletPlat =
          _recipe(id: 'p', category: 'Plat principal', ingredients: 'poulet');
      final dessert =
          _recipe(id: 'd', category: 'Dessert', ingredients: 'pomme, sucre');

      final both = RecipeFilters.empty()
        ..diets.addAll(['Plat principal', 'Végétarien']);
      expect(matchesFilters(lentilles, both), isTrue);
      expect(matchesFilters(pouletPlat, both), isFalse);
      expect(matchesFilters(dessert, both), isFalse);

      final types = RecipeFilters.empty()..diets.addAll(['Entrée', 'Dessert']);
      expect(matchesFilters(dessert, types), isTrue);
      expect(matchesFilters(lentilles, types), isFalse);

      expect(isDietRegime('Végétarien'), isTrue);
      expect(isDietRegime('Plat principal'), isFalse);
    });

    test('sortRecipes trie par temps croissant', () {
      final sorted = sortRecipes([poulet, curry], RecipeSortMode.tempsAsc);
      expect(sorted.map((r) => r.id), ['1', '2']);
    });

    RecipeDisplayModel scored(String id,
            {double? carbon, bool inSeason = false}) =>
        RecipeDisplayModel(
          id: id,
          title: id,
          category: 'plat',
          ingredients: '',
          duration: '',
          carbon: carbon == null
              ? null
              : RecipeCarbon(intensity: carbon, coverage: 1),
          season: RecipeSeason(score: inSeason ? 1 : 0, hasImported: false),
        );

    test('tri carbone : du moins au plus polluant, sans estimation en dernier',
        () {
      final sorted = sortRecipes(
        [
          scored('boeuf', carbon: 21),
          scored('inconnu'),
          scored('legumes', carbon: 0.6),
          scored('poulet', carbon: 3.5),
        ],
        RecipeSortMode.carboneAsc,
      );
      expect(
          sorted.map((r) => r.id), ['legumes', 'poulet', 'boeuf', 'inconnu']);
    });

    test('filtre « De saison » : garde seulement les recettes de saison', () {
      final filters = RecipeFilters.empty()..inSeasonOnly = true;
      expect(filters.activeCount, 1);
      expect(matchesFilters(scored('soupe', inSeason: true), filters), isTrue);
      expect(matchesFilters(scored('ratatouille'), filters), isFalse);
      expect(matchesFilters(_recipe(), filters), isFalse);
      expect(filters.copy().inSeasonOnly, isTrue);
      filters.reset();
      expect(filters.inSeasonOnly, isFalse);
    });
  });

  group('recommandations', () {
    final salade = _recipe(id: 'a', title: 'Salade', ingredients: 'tomate');
    final steak = _recipe(id: 'b', title: 'Steak frites', ingredients: 'boeuf');

    test('le régime du profil écarte les recettes incompatibles', () {
      final result = buildRecommendedRecipes(
        [salade, steak],
        [UserPreference(label: 'Régime', value: 'Végétarien')],
      );
      expect(result.map((r) => r.id), ['a']);
    });

    test('retourne la source si aucune recette ne correspond', () {
      final result = buildRecommendedRecipes(
        [steak],
        [UserPreference(label: 'Régime', value: 'Végan')],
      );
      expect(result.map((r) => r.id), ['b']);
    });
  });
}
