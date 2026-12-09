import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'season_calendar.dart' show SeasonCalendar;

/// Classe d'impact carbone d'une recette, de A (très faible) à E (très élevé).
enum CarbonGrade {
  a('A', 'Très faible', Color(0xFF2F6B3F)),
  b('B', 'Faible', Color(0xFF63A96E)),
  c('C', 'Moyen', Color(0xFFC9A227)),
  d('D', 'Élevé', Color(0xFFEA853D)),
  e('E', 'Très élevé', Color(0xFFC0392B));

  const CarbonGrade(this.letter, this.label, this.color);
  final String letter;
  final String label;
  final Color color;

  /// Seuils en kg CO2e par kg de plat : < 1,5 / 3 / 5 / 10, puis E.
  static CarbonGrade of(double intensity) {
    if (intensity < 1.5) return a;
    if (intensity < 3) return b;
    if (intensity < 5) return c;
    if (intensity < 10) return d;
    return e;
  }
}

/// Impact carbone estimé d'une recette.
class RecipeCarbon {
  /// kg CO2e par kg de plat (moyenne des ingrédients pondérée par leur masse).
  final double intensity;

  /// Part des ingrédients non négligeables reconnus (0 à 1).
  final double coverage;

  const RecipeCarbon({required this.intensity, required this.coverage});

  CarbonGrade get grade => CarbonGrade.of(intensity);

  /// « 2,4 kg CO2e/kg »
  String get intensityLabel =>
      '${intensity.toStringAsFixed(1).replaceAll('.', ',')} kg CO2e/kg';
}

/// Impact carbone des ingrédients, généré par `scripts/carbone_mapping.py`
/// d'après Agribalyse 4 (ADEME) dans `assets/data/carbone.json`. Vide tant que
/// [load] n'a pas réussi : les recettes n'ont alors pas d'étiquette.
class CarbonCalculator {
  /// Clé d'ingrédient ([SeasonCalendar.key]) → (grammes estimés, kg CO2e/kg),
  /// ou `null` pour un ingrédient négligeable (eau, sel, bouillon…).
  final Map<String, (double, double)?> ingredients;

  CarbonCalculator(this.ingredients);

  static CarbonCalculator instance = CarbonCalculator({});

  /// En dessous, trop d'ingrédients inconnus pour afficher une estimation.
  static const minCoverage = 0.75;

  static Future<void> load() async {
    final raw = await rootBundle.loadString('assets/data/carbone.json');
    instance =
        CarbonCalculator.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  factory CarbonCalculator.fromJson(Map<String, dynamic> json) {
    return CarbonCalculator({
      for (final e in (json['ingredients'] as Map<String, dynamic>).entries)
        e.key: switch (e.value) {
          [final num grams, final num co2, ...] => (
              grams.toDouble(),
              co2.toDouble()
            ),
          _ => null,
        },
    });
  }

  /// Impact de la recette, ou `null` si trop d'ingrédients sont inconnus.
  RecipeCarbon? evaluate(Iterable<String> ingredientNames) {
    var mass = 0.0, co2 = 0.0;
    var known = 0, counted = 0;
    for (final name in ingredientNames) {
      final key = SeasonCalendar.key(name);
      if (!ingredients.containsKey(key)) {
        counted++;
        continue;
      }
      final entry = ingredients[key];
      if (entry == null) continue; // négligeable
      final (grams, perKg) = entry;
      counted++;
      known++;
      mass += grams;
      co2 += grams * perKg;
    }
    if (mass <= 0 || counted == 0) return null;
    final coverage = known / counted;
    if (coverage < minCoverage) return null;
    return RecipeCarbon(intensity: co2 / mass, coverage: coverage);
  }
}
