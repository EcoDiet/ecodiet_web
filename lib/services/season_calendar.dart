import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../pages/recipe_infos/recipe_text.dart' show fixMojibake;

/// Un produit du calendrier de saison de l'ADEME (« Tomate », mois 6 à 9).
class SeasonProduct {
  final String name;
  final Set<int> months;

  /// Produit tropical toujours importé : jamais de saison en France.
  final bool imported;

  const SeasonProduct({
    required this.name,
    required this.months,
    this.imported = false,
  });

  /// Disponible presque toute l'année (oignon de conservation, cresson…) :
  /// ne dit rien de la saison d'une recette.
  bool get yearRound => months.length >= 10;
}

/// Saisonnalité d'une recette pour un mois donné.
class RecipeSeason {
  /// Part des produits frais significatifs qui sont de saison (0 à 1).
  final double score;

  /// La recette contient au moins un produit importé (avocat, mangue…).
  final bool hasImported;

  const RecipeSeason({required this.score, required this.hasImported});

  /// Tous les produits frais sont de saison et aucun n'est importé.
  bool get inSeason => score == 1 && !hasImported;
}

/// Calendrier de saison des ingrédients, généré par `scripts/saison_mapping.py`
/// dans `assets/data/saison.json`. Vide tant que [load] n'a pas réussi : les
/// recettes n'ont alors simplement pas de badge.
class SeasonCalendar {
  final Map<String, SeasonProduct> products;

  /// Clé d'ingrédient ([key]) → produits reconnus dans la ligne.
  final Map<String, List<String>> ingredients;

  SeasonCalendar({required this.products, required this.ingredients});

  static SeasonCalendar instance = SeasonCalendar(products: {}, ingredients: {});

  static Future<void> load() async {
    final raw = await rootBundle.loadString('assets/data/saison.json');
    instance = SeasonCalendar.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  factory SeasonCalendar.fromJson(Map<String, dynamic> json) {
    final products = <String, SeasonProduct>{
      for (final e in (json['produits'] as Map<String, dynamic>).entries)
        e.key: SeasonProduct(
          name: e.value['nom'] as String,
          months: {for (final m in e.value['mois'] as List) (m as num).toInt()},
          imported: e.value['importe'] == true,
        ),
    };
    final ingredients = <String, List<String>>{
      for (final e in (json['ingredients'] as Map<String, dynamic>).entries)
        e.key: [for (final s in e.value as List) s as String],
    };
    return SeasonCalendar(products: products, ingredients: ingredients);
  }

  /// Même normalisation que `cle_app` dans `scripts/saison_mapping.py`.
  static String key(String ingredient) => fixMojibake(ingredient)
      .replaceAll('"', '')
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Saison de la recette au mois [month] (1 à 12), ou `null` si elle n'a aucun
  /// produit frais significatif (féculents, viande, produits de toute l'année…).
  RecipeSeason? evaluate(Iterable<String> ingredientNames, int month) {
    final found = <SeasonProduct>{
      for (final name in ingredientNames)
        for (final slug in ingredients[key(name)] ?? const <String>[])
          if (products[slug] case final product?) product,
    };
    final hasImported = found.any((p) => p.imported);
    final significant =
        found.where((p) => !p.imported && !p.yearRound).toList();
    if (significant.isEmpty) return null;
    final inSeason = significant.where((p) => p.months.contains(month)).length;
    return RecipeSeason(
      score: inSeason / significant.length,
      hasImported: hasImported,
    );
  }
}
