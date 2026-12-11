import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'ingredient_text.dart';
import 'ingredient_weight.dart';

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

/// Étape du cycle de vie d'un aliment, dans l'ordre d'Agribalyse.
enum CarbonStage {
  agriculture('Agriculture', Icons.agriculture, Color(0xFF2F6B3F)),
  transformation('Transformation', Icons.factory_outlined, Color(0xFF63A96E)),
  packaging('Emballage', Icons.inventory_2_outlined, Color(0xFF8FBF97)),
  transport('Transport', Icons.local_shipping_outlined, Color(0xFFF4A259)),
  retail('Supermarché et distribution', Icons.storefront_outlined,
      Color(0xFFEA853D)),
  consumption('Consommation', Icons.soup_kitchen_outlined, Color(0xFF8D6E63));

  const CarbonStage(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

/// Impact carbone estimé d'une recette.
class RecipeCarbon {
  /// kg CO2e par kg de plat (moyenne des ingrédients pondérée par leur masse).
  final double intensity;

  /// Part des ingrédients non négligeables reconnus (0 à 1).
  final double coverage;

  /// kg CO2e par kg de plat pour chaque [CarbonStage], dans leur ordre ; leur
  /// somme vaut [intensity]. Vide si le détail n'est pas connu.
  final List<double> stages;

  /// kg CO2e de toute la recette, sur le poids avec os ; 0 si inconnu.
  final double totalKg;

  const RecipeCarbon({
    required this.intensity,
    required this.coverage,
    this.stages = const [],
    this.totalKg = 0,
  });

  /// kg CO2e d'une portion, ou `null` sans nombre de portions.
  double? perPortion(int? portions) =>
      portions == null || portions <= 0 || totalKg <= 0
          ? null
          : totalKg / portions;

  /// Part de [stage] dans l'impact (0 à 1), ou 0 sans détail.
  double share(CarbonStage stage) =>
      stages.length == CarbonStage.values.length && intensity > 0
          ? stages[stage.index] / intensity
          : 0;

  CarbonGrade get grade => CarbonGrade.of(intensity);

  /// « 2,4 kg CO2e/kg »
  String get intensityLabel =>
      '${intensity.toStringAsFixed(1).replaceAll('.', ',')} kg CO2e/kg';
}

/// Impact d'une ligne d'ingrédient : produit Agribalyse et masse estimée.
class IngredientImpact {
  /// Code Agribalyse, ou `null` pour un ingrédient négligeable (eau, sel…).
  final String? code;

  /// Masse avec les os, pour le carbone.
  final double grams;

  /// Masse sans les os, pour les valeurs nutritionnelles.
  final double netGrams;

  /// kg CO2e par kg de produit.
  final double co2PerKg;

  /// Viande dont le poids ou le produit est inconnu (« 1 queue de porc »,
  /// « 1 canette ») : la recette n'a pas d'estimation.
  final bool hasUnknownWeight;

  const IngredientImpact(this.code, this.grams, this.co2PerKg,
      {double? netGrams})
      : netGrams = netGrams ?? grams,
        hasUnknownWeight = false;

  const IngredientImpact._unknownWeight()
      : code = null,
        grams = 0,
        netGrams = 0,
        co2PerKg = 0,
        hasUnknownWeight = true;

  static const negligible = IngredientImpact(null, 0, 0);
  static const unknownWeight = IngredientImpact._unknownWeight();

  bool get isNegligible => code == null && !hasUnknownWeight;
}

class _Rule {
  final RegExp pattern;
  final String code;
  final double piece;
  const _Rule(this.pattern, this.code, this.piece);
}

/// Règles d'impact carbone générées par `scripts/carbone_mapping.py` d'après
/// Agribalyse 4 (ADEME) dans `assets/data/carbone.json`. Chaque ligne
/// d'ingrédient est classée ici, au premier usage, avec la même logique que
/// `analyser` dans le script : une recette ajoutée après coup l'est aussi.
/// Vide tant que [load] n'a pas réussi : les recettes n'ont alors pas
/// d'étiquette.
class CarbonCalculator {
  final Map<String, double> _co2;
  final Map<String, List<double>> _stages;
  final RegExp? _negligible;
  final List<_Rule> _rules;
  final WeightTable _weights;
  final double _defaultPiece, _spicePiece, _bulk;
  final String _spicePrefix;
  final Map<String, double> _ceilings;
  final _cache = <String, IngredientImpact?>{};

  CarbonCalculator._(
    this._co2,
    this._stages,
    this._negligible,
    this._rules,
    this._weights,
    this._defaultPiece,
    this._spicePiece,
    this._bulk,
    this._spicePrefix,
    this._ceilings,
  );

  CarbonCalculator.empty()
      : this._({}, {}, null, const [], const WeightTable.empty(), 100, 2, 50,
            '11', const {});

  static CarbonCalculator instance = CarbonCalculator.empty();

  /// En dessous, trop d'ingrédients inconnus pour afficher une estimation.
  static const minCoverage = 0.75;

  static Future<void> load() async {
    final raw = await rootBundle.loadString('assets/data/carbone.json');
    instance =
        CarbonCalculator.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  factory CarbonCalculator.fromJson(Map<String, dynamic> json) {
    double number(Object? v) => (v as num).toDouble();
    return CarbonCalculator._(
      {
        for (final e in (json['produits'] as Map<String, dynamic>).entries)
          e.key: number(e.value['co2']),
      },
      {
        for (final e in (json['produits'] as Map<String, dynamic>).entries)
          if (e.value['etapes'] case final List stages
              when stages.length == CarbonStage.values.length)
            e.key: [for (final v in stages) number(v)],
      },
      RegExp(json['negligeable'] as String),
      [
        for (final r in json['regles'] as List)
          _Rule(RegExp(r[0] as String), r[1] as String, number(r[2])),
      ],
      WeightTable.fromJson(json),
      number(json['piece_defaut']),
      number(json['piece_epice']),
      number(json['vrac']),
      json['prefixe_epice'] as String,
      {
        for (final e in (json['plafonds'] as Map<String, dynamic>).entries)
          e.key: number(e.value),
      },
    );
  }

  /// Règle trouvée le plus tôt dans le texte, puis la plus longue, avec le
  /// texte reconnu.
  (_Rule, String)? _product(String text) {
    _Rule? best;
    Match? found;
    for (final rule in _rules) {
      final m = rule.pattern.firstMatch(text);
      if (m == null) continue;
      if (found == null ||
          m.start < found.start ||
          (m.start == found.start && m.end > found.end)) {
        best = rule;
        found = m;
      }
    }
    return best == null ? null : (best, found![0]!);
  }

  /// Première position, dans [text], d'une règle du produit [code].
  int _position(String text, String code) {
    var first = text.length;
    for (final rule in _rules) {
      if (rule.code != code) continue;
      final m = rule.pattern.firstMatch(text);
      if (m != null && m.start < first) first = m.start;
    }
    return first;
  }

  /// Masse estimée d'une ligne, avec [piece] grammes par pièce quand elle
  /// n'a pas d'unité (sert au score santé pour le sel et les bouillons).
  double estimateGrams(String ingredient, double piece) => _weights.measure(
      simplifyQuantity(normalizeIngredient(ingredient)), piece);

  /// Impact d'une ligne, [IngredientImpact.negligible] pour l'eau ou le sel,
  /// [IngredientImpact.unknownWeight] pour un morceau de viande sans poids connu,
  /// ou `null` si aucun produit n'est reconnu.
  IngredientImpact? analyse(String ingredient) =>
      _cache.putIfAbsent(ingredient, () {
        final text = simplifyQuantity(normalizeIngredient(ingredient));
        final main = mainClause(text);
        // « 1 bouillon de poule » : le mot négligeable vient avant le produit.
        final negligible = _negligible?.firstMatch(main);
        final found = _product(main) ?? _product(text);
        if (negligible != null &&
            (found == null ||
                negligible.start <= _position(main, found.$1.code))) {
          return IngredientImpact.negligible;
        }
        if (found == null) {
          return _weights.namesMeat(main)
              ? IngredientImpact.unknownWeight
              : null;
        }
        final (rule, matched) = found;
        final spice = rule.code.startsWith(_spicePrefix);
        final weight = _weights.weigh(
          text,
          rule: matched,
          piece: rule.piece,
          fallback: spice ? _spicePiece : _defaultPiece,
          bulk: spice ? _spicePiece : _bulk,
        );
        if (weight == null) return IngredientImpact.unknownWeight;
        final ceiling = _ceilings[rule.code] ?? double.infinity;
        return IngredientImpact(
          rule.code,
          min(weight.gross, ceiling),
          _co2[rule.code] ?? 0,
          netGrams: min(weight.net, ceiling),
        );
      });

  /// Impact de la recette, ou `null` si trop d'ingrédients sont inconnus ou si
  /// le poids d'une viande l'est.
  RecipeCarbon? evaluate(Iterable<String> ingredientNames) {
    var mass = 0.0, co2 = 0.0;
    final stages = List.filled(CarbonStage.values.length, 0.0);
    var detailed = true;
    var known = 0, counted = 0;
    for (final name in ingredientNames) {
      final impact = analyse(name);
      if (impact == null) {
        counted++;
        continue;
      }
      if (impact.hasUnknownWeight) return null;
      if (impact.isNegligible) continue;
      counted++;
      known++;
      mass += impact.grams;
      co2 += impact.grams * impact.co2PerKg;
      final detail = _stages[impact.code];
      if (detail == null) {
        detailed = false;
      } else {
        for (var i = 0; i < stages.length; i++) {
          stages[i] += impact.grams * detail[i];
        }
      }
    }
    if (mass <= 0 || counted == 0) return null;
    final coverage = known / counted;
    if (coverage < minCoverage) return null;
    return RecipeCarbon(
      intensity: co2 / mass,
      coverage: coverage,
      totalKg: co2 / 1000,
      stages: detailed ? [for (final s in stages) s / mass] : const [],
    );
  }
}
