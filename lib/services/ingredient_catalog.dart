import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'ingredient_text.dart';
import 'ingredient_weight.dart';

/// Un ingrédient de `data/ingredients.csv`. Macros et CO2 valent pour la
/// quantité [reference] (« 1 pièce », « 100 g ») : macros sur [netGrams], sans
/// os, CO2 sur [grossGrams], avec os.
class CatalogIngredient {
  final String name;
  final String reference;
  final double netGrams, grossGrams;
  final double kcal, proteins, carbs, fat, fiber;
  final double co2Kg;
  final bool isDessert, isMeal, isBreakfast;

  CatalogIngredient.fromJson(Map<String, dynamic> json)
      : name = json['nom'] as String,
        reference = json['reference'] as String,
        netGrams = (json['poids'] as num).toDouble(),
        grossGrams = (json['poids_avec_os'] as num).toDouble(),
        kcal = (json['kcal'] as num).toDouble(),
        proteins = (json['proteines'] as num).toDouble(),
        carbs = (json['glucides'] as num).toDouble(),
        fat = (json['lipides'] as num).toDouble(),
        fiber = (json['fibres'] as num).toDouble(),
        co2Kg = (json['co2'] as num).toDouble(),
        isDessert = json['dessert'] as bool,
        isMeal = json['repas'] as bool,
        isBreakfast = json['petit_dejeuner'] as bool;
}

/// Les ingrédients de l'app, générés par `scripts/generer_ingredients.py` dans
/// `assets/data/ingredients.json`. Vide tant que [load] n'a pas réussi.
class IngredientCatalog {
  IngredientCatalog._(this._entries);

  IngredientCatalog.empty() : this._(const []);

  factory IngredientCatalog.fromJson(Map<String, dynamic> json) =>
      IngredientCatalog._([
        for (final i in json['ingredients'] as List)
          (
            CatalogIngredient.fromJson(i as Map<String, dynamic>),
            [for (final m in i['motifs'] as List) RegExp('\\b$m')],
          ),
      ]);

  final List<(CatalogIngredient, List<RegExp>)> _entries;

  static IngredientCatalog instance = IngredientCatalog.empty();

  static Future<void> load() async {
    final raw = await rootBundle.loadString('assets/data/ingredients.json');
    instance =
        IngredientCatalog.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Iterable<CatalogIngredient> get all => _entries.map((e) => e.$1);

  /// L'ingrédient d'une ligne de recette (« 4 cuisses de lapin »), ou `null`.
  CatalogIngredient? find(String line) {
    final text = simplifyQuantity(normalizeIngredient(line));
    return _match(mainClause(text)) ?? _match(text);
  }

  /// Le nom trouvé le plus tôt, puis le plus long.
  CatalogIngredient? _match(String text) {
    CatalogIngredient? best;
    Match? found;
    for (final (ingredient, patterns) in _entries) {
      for (final pattern in patterns) {
        final m = pattern.firstMatch(text);
        if (m == null) continue;
        if (found == null ||
            m.start < found.start ||
            (m.start == found.start && m.end > found.end)) {
          best = ingredient;
          found = m;
        }
      }
    }
    return best;
  }
}
