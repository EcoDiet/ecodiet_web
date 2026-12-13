import 'package:eco_diet_v0/models/account_options.dart';
import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/models/recipe_display.dart';
import 'package:eco_diet_v0/models/recipe_filters.dart';
import 'package:eco_diet_v0/models/user.dart' show UserPreferences;
import 'package:eco_diet_v0/rules/carbon_calculator.dart';
import 'package:eco_diet_v0/rules/draft_ingredients.dart';
import 'package:eco_diet_v0/rules/filter_labels.dart';
import 'package:eco_diet_v0/rules/goal_fit.dart';
import 'package:eco_diet_v0/rules/ingredient_text.dart';
import 'package:eco_diet_v0/rules/recipe_filtering.dart';
import 'package:eco_diet_v0/rules/season_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/lines.dart';

RecipeDisplayModel _recipe({
  String id = '1',
  String title = 'Recette',
  String category = 'plat',
  String ingredients = '',
  String utensils = '',
  String allergens = '',
  int? durationMinutes,
}) {
  return RecipeDisplayModel(
    id: id,
    title: title,
    category: category,
    ingredients: lines(ingredients),
    utensils: lines(utensils),
    allergens: lines(allergens),
    durationMinutes: durationMinutes,
  );
}

void main() {
  group('normalizeAscii : une seule réparation des accents', () {
    test('résultats gardés', () {
      const kept = {
        'crÃ¨me fraÃ®che': 'creme fraiche',
        'Ã©pinards': 'epinards',
        'pÃªche': 'peche',
        'NoÃ«l': 'Noel',
        'Ã  la': 'a la',
        'gÃ¢teau': 'gateau',
        'franÃ§ais': 'francais',
        'maÃ¯s': 'mais',
        'cÃ´te': 'cote',
        'oÃ¹': 'ou',
        'brÃ»lÃ©e': 'brulee',
        'Ã¼ber': 'uber',
        'bÅ“uf': 'boeuf',
        'Crème brûlée': 'Creme brulee',
        'Œuf': 'OEuf',
        'plain text': 'plain text',
      };
      kept.forEach(
          (raw, ascii) => expect(normalizeAscii(raw), ascii, reason: raw));
    });

    test('mojibake complet réparé, comme à l\'affichage', () {
      const fixed = {
        'Ã\u00a0 la': 'a la',
        'Ã‰té': 'Ete',
        'cafÃƒÂ©': 'cafe',
        'cÅ\u0093ur': 'coeur',
      };
      fixed.forEach(
          (raw, ascii) => expect(normalizeAscii(raw), ascii, reason: raw));
    });

    test('ponctuation typographique ramenée à sa forme simple', () {
      expect(normalizeAscii('l\u2019huile'), "l'huile");
      expect(normalizeAscii('\u201cbio\u201d'), '"bio"');
    });
  });

  group('normalisation', () {
    test('normalizeAscii retire les accents et ligatures', () {
      expect(normalizeAscii('Bœuf crème brûlée'), 'Boeuf creme brulee');
    });

    test('ingredientFilterLabel canonise les quantités et pluriels', () {
      expect(ingredientFilterLabel('200 g de tomates'), 'Tomate');
      expect(ingredientFilterLabel('2 œufs'), 'Oeuf');
      expect(ingredientFilterLabel('1 sachet de levure'), 'Levure');
    });
  });

  group('recherche et filtres', () {
    final curry = _recipe(
      title: 'Curry de lentilles',
      ingredients: 'lentilles, curry, lait de coco',
      utensils: 'Casserole',
      durationMinutes: 30,
    );
    final chicken = _recipe(
      id: '2',
      title: 'Poulet rôti',
      ingredients: 'poulet, beurre',
      utensils: 'Four',
      allergens: 'Lactose',
      durationMinutes: 60,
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
      expect(matchesFilters(chicken, filters), isFalse);
    });

    test('un allergène sélectionné exclut la recette', () {
      final filters = RecipeFilters.empty()..allergens.add('Lactose');
      expect(matchesFilters(chicken, filters), isFalse);
      expect(matchesFilters(curry, filters), isTrue);
    });

    test('régime végétarien exclut la viande', () {
      final filters = RecipeFilters.empty()..diets.add('Végétarien');
      expect(matchesFilters(curry, filters), isTrue);
      expect(matchesFilters(chicken, filters), isFalse);
    });

    test('type de plat ET régime ; dans un groupe, l\'un ou l\'autre', () {
      final lentils = _recipe(
          id: 'l', category: 'Plat principal', ingredients: 'lentilles, riz');
      final chickenMain =
          _recipe(id: 'p', category: 'Plat principal', ingredients: 'poulet');
      final dessert =
          _recipe(id: 'd', category: 'Dessert', ingredients: 'pomme, sucre');

      final both = RecipeFilters.empty()
        ..diets.addAll(['Plat principal', 'Végétarien']);
      expect(matchesFilters(lentils, both), isTrue);
      expect(matchesFilters(chickenMain, both), isFalse);
      expect(matchesFilters(dessert, both), isFalse);

      final types = RecipeFilters.empty()..diets.addAll(['Entrée', 'Dessert']);
      expect(matchesFilters(dessert, types), isTrue);
      expect(matchesFilters(lentils, types), isFalse);

      expect(isDietLabel('Végétarien'), isTrue);
      expect(isDietLabel('Plat principal'), isFalse);
    });

    test('durée : même format que la fiche, minutes pour filtres et tri', () {
      RecipeDisplayModel of(String id, int minutes) =>
          RecipeDisplayModel.fromPreview(RecipePreview(
              recipeId: id,
              title: id,
              photo: '',
              durationMinutes: minutes,
              timeBinId: 0));
      final long = of('long', 285);
      final short = of('court', 30);

      expect(long.duration, '4h 45min');
      expect(long.durationMinutes, 285);
      expect(short.duration, '30 min');
      expect(of('inconnue', 0).duration, '');
      expect(of('inconnue', 0).durationMinutes, isNull);

      final max4h = RecipeFilters.empty()..maxTimeMinutes = 240;
      expect(matchesFilters(long, max4h), isFalse);
      expect(matchesFilters(short, max4h), isTrue);
      expect(
          sortRecipes([long, short], RecipeSortMode.durationAsc)
              .map((r) => r.id),
          ['court', 'long']);
    });

    test('sortRecipes trie par temps croissant', () {
      final sorted = sortRecipes([chicken, curry], RecipeSortMode.durationAsc);
      expect(sorted.map((r) => r.id), ['1', '2']);
    });

    RecipeDisplayModel scored(String id,
            {double? carbon, bool inSeason = false}) =>
        RecipeDisplayModel(
          id: id,
          title: id,
          category: 'plat',
          ingredients: const [],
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
        RecipeSortMode.carbonAsc,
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
    final salad = _recipe(id: 'a', title: 'Salade', ingredients: 'tomate');
    final steak = _recipe(id: 'b', title: 'Steak frites', ingredients: 'boeuf');

    test('le régime du profil écarte les recettes incompatibles', () {
      final result = buildRecommendedRecipes(
        [salad, steak],
        const UserPreferences(diet: 'Végétarien'),
      );
      expect(result.map((r) => r.id), ['a']);
    });

    test('jamais une recette contraire au profil, même si rien ne convient',
        () {
      final result = buildRecommendedRecipes(
        [steak],
        const UserPreferences(diet: 'Végan'),
      );
      expect(result, isEmpty);
      final cake = _recipe(id: 'c', ingredients: '200 g de farine, sucre');
      expect(
          buildRecommendedRecipes(
              [cake], const UserPreferences(allergies: {'gluten'})),
          isEmpty);
    });

    test('régime choisi dans les filtres : appliqué s\'il reste des recettes',
        () {
      const prefs = UserPreferences();
      expect(
          buildRecommendedRecipes([salad, steak], prefs,
              selectedDietFilters: {'Végétarien'}).map((r) => r.id),
          ['a']);
      expect(
          buildRecommendedRecipes([steak], prefs,
              selectedDietFilters: {'Végan'}).map((r) => r.id),
          ['b']);
    });
  });

  group('filtre « Exclure un allergène » : même règle que les recommandations',
      () {
    bool kept(RecipeDisplayModel r, String allergen) =>
        matchesFilters(r, RecipeFilters.empty()..allergens = {allergen});

    test('un cake à la farine est exclu par « Gluten » sans étiquette', () {
      final cake = _recipe(ingredients: '200 g de farine, 3 oeufs');
      expect(kept(cake, 'Gluten'), isFalse);
      expect(kept(cake, 'Œuf'), isFalse);
      expect(kept(cake, 'Soja'), isTrue);
    });

    test('libellés français reconnus, faux amis ignorés', () {
      final almonds = _recipe(ingredients: 'amandes effilées');
      expect(kept(almonds, 'Fruits à coque'), isFalse);
      final curry = _recipe(ingredients: 'lait de coco, riz');
      expect(kept(curry, 'Lactose'), isTrue);
      final tagged = _recipe(allergens: 'sulfites');
      expect(kept(tagged, 'Sulfites'), isFalse);
    });
  });

  group('règles uniques', () {
    test('une seule table d\'accents', () {
      expect(removeAccents('Épinards à la crème, Œuf'),
          'Epinards a la creme, OEuf');
      expect(normalizeAscii('crÃ©me Bœuf'), 'creme Boeuf');
      // Suggestions de la publication : « oeuf » trouve « œuf ».
      expect(matchingSuggestions(['œuf', 'farine'], 'oeuf'), ['œuf']);
    });

    test('régime requis : végan, puis pescétarien, puis végétarien', () {
      expect(requiredDietLevel(['vegetarian', 'vegan']), DietLevel.vegan);
      expect(requiredDietLevel(['Végétarien', 'pescatarian']),
          DietLevel.pescetarian);
      expect(requiredDietLevel(['omnivore']), isNull);
    });

    test('plus de filtres « Sans gluten » ou « Sans lactose » sans effet', () {
      expect(fallbackDiets.where((d) => d.startsWith('Sans')), isEmpty);
    });

    test('objectifs de l\'inscription tirés de UserGoal', () {
      expect(
          goalOptions.map((o) => o.label), UserGoal.values.map((g) => g.label));
      expect(dietOptions.firstWhere((d) => d.value == 'vegan').label, 'Végan');
    });
  });
}
