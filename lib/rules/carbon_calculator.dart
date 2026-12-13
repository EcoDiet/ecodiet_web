import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'ingredient_text.dart';
import '../utils/app_colors.dart';

/// Classe d'impact carbone d'une recette, de A (très faible) à E (très élevé).
enum CarbonGrade {
  a('A', 'Très faible', AppColors.green),
  b('B', 'Faible', AppColors.lightGreen),
  c('C', 'Moyen', AppColors.gold),
  d('D', 'Élevé', AppColors.orangeDark),
  e('E', 'Très élevé', AppColors.error);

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
  agriculture('Agriculture', Icons.agriculture, AppColors.green),
  transformation(
      'Transformation', Icons.factory_outlined, AppColors.lightGreen),
  packaging('Emballage', Icons.inventory_2_outlined, AppColors.paleGreen),
  transport('Transport', Icons.local_shipping_outlined, AppColors.orange),
  retail('Supermarché et distribution', Icons.storefront_outlined,
      AppColors.orangeDark),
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

  const RecipeCarbon({
    required this.intensity,
    required this.coverage,
    this.stages = const [],
  });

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
  final double grams;

  /// kg CO2e par kg de produit.
  final double co2PerKg;

  /// Masse tirée d'un poids par pièce (« 1 cuisse de dinde »), pas d'une
  /// unité (« 700 g », « 2 cuillères ») : le score santé peut la corriger
  /// avec un poids écrit plus loin dans la ligne.
  final bool byPiece;

  const IngredientImpact(this.code, this.grams, this.co2PerKg,
      {this.byPiece = false});

  static const negligible = IngredientImpact(null, 0, 0);

  bool get isNegligible => code == null;
}

class _Rule {
  final RegExp pattern;
  final String code;
  final double piece;
  const _Rule(this.pattern, this.code, this.piece);
}

final _number = RegExp(r'^(\d+(?:[.,]\d+)?)(?:\s*/\s*(\d+))?\s*');
final _one = RegExp(r'^(un|une) ');
final _half = RegExp(r'^(demi|une demie?) ');
final _adjective =
    RegExp(r'^(petite?s?|grosse?s?|belles?|bonnes?|bon|beau|gros) ');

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
  final List<(RegExp, double)> _units;
  final double _defaultPiece, _spicePiece, _bulk;
  final String _spicePrefix;
  final Map<String, double> _ceilings;
  final _cache = <String, IngredientImpact?>{};

  CarbonCalculator._(
    this._co2,
    this._stages,
    this._negligible,
    this._rules,
    this._units,
    this._defaultPiece,
    this._spicePiece,
    this._bulk,
    this._spicePrefix,
    this._ceilings,
  );

  CarbonCalculator.empty()
      : this._({}, {}, null, const [], const [], 100, 2, 50, '11', const {});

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
          if (e.value['etapes'] case final List<dynamic> stages
              when stages.length == CarbonStage.values.length)
            e.key: [for (final v in stages) number(v)],
      },
      RegExp(json['negligeable'] as String),
      [
        for (final r in json['regles'] as List)
          _Rule(RegExp(r[0] as String), r[1] as String, number(r[2])),
      ],
      [
        for (final u in json['unites'] as List)
          (RegExp('^(?:${u[0]})\\b'), number(u[1])),
      ],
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

  /// Règle trouvée le plus tôt dans le texte, puis la plus longue.
  _Rule? _product(String text) {
    _Rule? best;
    int? bestStart, bestLength;
    for (final rule in _rules) {
      final m = rule.pattern.firstMatch(text);
      if (m == null) continue;
      final length = m.end - m.start;
      if (best == null ||
          m.start < bestStart! ||
          (m.start == bestStart && length > bestLength!)) {
        best = rule;
        bestStart = m.start;
        bestLength = length;
      }
    }
    return best;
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

  /// Masse estimée en grammes (« 1.5 kg », « 2 cuillères à soupe », « 3 »…).
  double _mass(String text, double piece, {required bool spice}) =>
      _measure(text, piece, spice: spice).$1;

  /// Masse estimée, et vrai si elle vient d'un poids par pièce.
  (double, bool) _measure(String text, double piece, {required bool spice}) {
    var t = text;
    double? n;
    final number = _number.firstMatch(t);
    if (number != null) {
      n = double.parse(number[1]!.replaceAll(',', '.'));
      if (number[2] != null) n /= double.parse(number[2]!);
      t = t.substring(number.end);
    } else if (_one.hasMatch(t)) {
      n = 1;
      t = t.substring(t.indexOf(' ') + 1);
    } else if (_half.hasMatch(t)) {
      n = 0.5;
      t = t.substring(t.indexOf(' ') + 1);
    }
    if (t.startsWith('demi ') || t.startsWith('demie ')) {
      n = (n == null || n == 0 ? 1 : n) * 0.5;
      t = t.substring(t.indexOf(' ') + 1);
    }
    t = t.replaceFirst(_adjective, '');
    for (final (unit, grams) in _units) {
      if (unit.hasMatch(t)) return ((n ?? 1) * grams, false);
    }
    if (piece == 0) {
      piece = spice ? _spicePiece : (n != null ? _defaultPiece : _bulk);
    }
    return ((n ?? 1) * piece, true);
  }

  /// Masse estimée d'une ligne, avec [piece] grammes par pièce quand elle
  /// n'a pas d'unité (sert au score santé pour le sel et les bouillons).
  double estimateGrams(String ingredient, double piece) =>
      _mass(mainClause(normalizeIngredient(ingredient)), piece, spice: false);

  /// Impact d'une ligne, [IngredientImpact.negligible] pour l'eau ou le sel,
  /// ou `null` si aucun produit n'est reconnu.
  IngredientImpact? analyse(String ingredient) =>
      _cache.putIfAbsent(ingredient, () {
        final text = normalizeIngredient(ingredient);
        final main = mainClause(text);
        // « 1 bouillon de poule » : le mot négligeable vient avant le produit.
        final negligible = _negligible?.firstMatch(main);
        final rule = _product(main) ?? _product(text);
        if (negligible != null &&
            (rule == null || negligible.start <= _position(main, rule.code))) {
          return IngredientImpact.negligible;
        }
        if (rule == null) return null;
        var (grams, byPiece) = _measure(main, rule.piece,
            spice: rule.code.startsWith(_spicePrefix));
        final ceiling = _ceilings[rule.code];
        if (ceiling != null && grams > ceiling) grams = ceiling;
        return IngredientImpact(rule.code, grams, _co2[rule.code] ?? 0,
            byPiece: byPiece);
      });

  /// Impact de la recette, ou `null` si trop d'ingrédients sont inconnus.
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
      stages: detailed ? [for (final s in stages) s / mass] : const [],
    );
  }
}
