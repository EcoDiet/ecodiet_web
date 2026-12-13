import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'ingredient_text.dart';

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

/// Calendrier de saison et règles de reconnaissance des produits, générés par
/// `scripts/saison_mapping.py` dans `assets/data/saison.json`. Chaque ligne
/// d'ingrédient est classée ici, au premier usage : une recette ajoutée après
/// coup l'est aussi. Vide tant que [load] n'a pas réussi : les recettes n'ont
/// alors simplement pas de badge.
class SeasonCalendar {
  final Map<String, SeasonProduct> products;

  /// Produit transformé (conserve, surgelé, coulis…) : la ligne est écartée.
  final RegExp? _processed;

  /// (produit, motif) appliqués au texte normalisé, puis au texte en minuscules
  /// avec ses accents.
  final List<(String, RegExp)> _rules;
  final List<(String, RegExp)> _rawRules;

  final _cache = <String, List<String>>{};

  SeasonCalendar._(this.products, this._processed, this._rules, this._rawRules);

  SeasonCalendar.empty() : this._({}, null, const [], const []);

  static SeasonCalendar instance = SeasonCalendar.empty();

  static Future<void> load() async {
    final raw = await rootBundle.loadString('assets/data/saison.json');
    instance = SeasonCalendar.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  factory SeasonCalendar.fromJson(Map<String, dynamic> json) {
    List<(String, RegExp)> rules(String key) => [
          for (final r in json[key] as List)
            (r[0] as String, RegExp(r[1] as String)),
        ];
    return SeasonCalendar._(
      {
        for (final e in (json['produits'] as Map<String, dynamic>).entries)
          e.key: SeasonProduct(
            name: e.value['nom'] as String,
            months: {
              for (final m in e.value['mois'] as List) (m as num).toInt()
            },
            imported: e.value['importe'] == true,
          ),
      },
      RegExp(json['transforme'] as String),
      rules('regles'),
      rules('regles_brutes'),
    );
  }

  /// Produits du calendrier reconnus dans une ligne d'ingrédient
  /// (« 4 poireaux » → poireau). Même logique que `produits` dans le script.
  List<String> productsOf(String ingredient) =>
      _cache.putIfAbsent(ingredient, () {
        final text = normalizeIngredient(ingredient);
        // « 2 tomates fraîches ou pelées » : la conserve n'est qu'une alternative.
        if (_processed?.hasMatch(mainClause(text)) ?? true) return const [];
        final raw = lowerIngredient(ingredient);
        return [
          for (final (slug, rule) in _rules)
            if (rule.hasMatch(text)) slug,
          for (final (slug, rule) in _rawRules)
            if (rule.hasMatch(raw)) slug,
        ];
      });

  /// Saison de la recette au mois [month] (1 à 12), ou `null` si elle n'a aucun
  /// produit frais significatif (féculents, viande, produits de toute l'année…).
  RecipeSeason? evaluate(Iterable<String> ingredientNames, int month) {
    final found = <SeasonProduct>{
      for (final name in ingredientNames)
        for (final slug in productsOf(name))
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
