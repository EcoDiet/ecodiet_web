import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'carbon_calculator.dart';
import 'ingredient_text.dart';
import 'micronutrients.dart';
import '../utils/app_colors.dart';

/// Note santé d'une recette, de A (meilleure) à E, d'après la méthode de
/// calcul du Nutri-Score 2023 pour les aliments en général.
///
/// C'est une estimation à partir des ingrédients crus (table Ciqual), pas le
/// logo officiel : Nutri-Score est une marque de Santé publique France.
enum HealthGrade {
  a('A', 'Très bonne', AppColors.green),
  b('B', 'Bonne', AppColors.lightGreen),
  c('C', 'Moyenne', AppColors.gold),
  d('D', 'Médiocre', AppColors.orangeDark),
  e('E', 'Mauvaise', AppColors.error);

  const HealthGrade(this.letter, this.label, this.color);
  final String letter;
  final String label;
  final Color color;

  /// Seuils 2023 des aliments en général.
  static HealthGrade of(int score) {
    if (score <= 0) return a;
    if (score <= 2) return b;
    if (score <= 10) return c;
    if (score <= 18) return d;
    return e;
  }
}

/// Valeurs nutritionnelles pour une quantité donnée (100 g ou une portion).
class NutritionFacts {
  const NutritionFacts({
    this.kj = 0,
    this.kcal = 0,
    this.proteins = 0,
    this.carbs = 0,
    this.fat = 0,
    this.sugars = 0,
    this.fiber = 0,
    this.saturatedFat = 0,
    this.salt = 0,
  });

  final double kj,
      kcal,
      proteins,
      carbs,
      fat,
      sugars,
      fiber,
      saturatedFat,
      salt;

  NutritionFacts operator +(NutritionFacts o) => NutritionFacts(
        kj: kj + o.kj,
        kcal: kcal + o.kcal,
        proteins: proteins + o.proteins,
        carbs: carbs + o.carbs,
        fat: fat + o.fat,
        sugars: sugars + o.sugars,
        fiber: fiber + o.fiber,
        saturatedFat: saturatedFat + o.saturatedFat,
        salt: salt + o.salt,
      );

  NutritionFacts scaled(double factor) => NutritionFacts(
        kj: kj * factor,
        kcal: kcal * factor,
        proteins: proteins * factor,
        carbs: carbs * factor,
        fat: fat * factor,
        sugars: sugars * factor,
        fiber: fiber * factor,
        saturatedFat: saturatedFat * factor,
        salt: salt * factor,
      );
}

/// Nombre de seuils dépassés (strictement) par [value].
int _points(double value, List<double> thresholds) {
  var points = 0;
  for (final t in thresholds) {
    if (value > t) points++;
  }
  return points;
}

/// Détail du calcul, pour l'expliquer à l'écran.
class HealthScore {
  const HealthScore({
    required this.energyPoints,
    required this.sugarPoints,
    required this.saturatedFatPoints,
    required this.saltPoints,
    required this.proteinPoints,
    required this.fiberPoints,
    required this.fruitVegPoints,
    required this.proteinsCounted,
  });

  /// Barèmes 2023 des aliments en général, pour 100 g.
  factory HealthScore.of(NutritionFacts per100g, double fruitVegPercent) {
    final energy =
        _points(per100g.kj, [for (var i = 1; i <= 10; i++) 335.0 * i]);
    final sugars = _points(per100g.sugars,
        const [3.4, 6.8, 10, 14, 17, 20, 24, 27, 31, 34, 37, 41, 44, 48, 51]);
    final saturated =
        _points(per100g.saturatedFat, const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    final salt = _points(per100g.salt, [for (var i = 1; i <= 20; i++) 0.2 * i]);
    final proteins =
        _points(per100g.proteins, const [2.4, 4.8, 7.2, 9.6, 12, 14, 17]);
    final fiber = _points(per100g.fiber, const [3.0, 4.1, 5.2, 6.3, 7.4]);
    final fruitVeg = fruitVegPercent > 80
        ? 5
        : fruitVegPercent > 60
            ? 2
            : fruitVegPercent > 40
                ? 1
                : 0;
    final negative = energy + sugars + saturated + salt;
    return HealthScore(
      energyPoints: energy,
      sugarPoints: sugars,
      saturatedFatPoints: saturated,
      saltPoints: salt,
      proteinPoints: proteins,
      fiberPoints: fiber,
      fruitVegPoints: fruitVeg,
      // Un plat déjà trop riche ne se rattrape pas par ses protéines.
      proteinsCounted: negative < 11 || fruitVeg == 5,
    );
  }

  final int energyPoints, sugarPoints, saturatedFatPoints, saltPoints;
  final int proteinPoints, fiberPoints, fruitVegPoints;
  final bool proteinsCounted;

  int get negativePoints =>
      energyPoints + sugarPoints + saturatedFatPoints + saltPoints;
  int get positivePoints =>
      fiberPoints + fruitVegPoints + (proteinsCounted ? proteinPoints : 0);

  /// Plus il est bas, meilleure est la recette.
  int get value => negativePoints - positivePoints;
  HealthGrade get grade => HealthGrade.of(value);
}

/// Valeurs nutritionnelles et note santé d'une recette.
class RecipeNutrition {
  const RecipeNutrition({
    required this.per100g,
    required this.totalGrams,
    required this.fruitVegPercent,
    required this.coverage,
    this.micro100g = const {},
  });

  final NutritionFacts per100g;

  /// Vitamines et minéraux pour 100 g (mg ou µg, voir [Micronutrient.unit]),
  /// seulement ceux que Ciqual donne pour presque tous les ingrédients
  /// ([NutritionCalculator.microMinCoverage]).
  final Map<Micronutrient, double> micro100g;

  /// « Riche en fer », « source de calcium »… pour 100 g.
  List<MicronutrientHighlight> get microHighlights =>
      micronutrientHighlights(micro100g);

  /// Masse des ingrédients comptés (crus, sans l'eau).
  final double totalGrams;

  /// Part des fruits, légumes et légumineuses, en % de la masse.
  final double fruitVegPercent;

  /// Part des lignes d'ingrédients reconnues.
  final double coverage;

  HealthScore get score => HealthScore.of(per100g, fruitVegPercent);
  HealthGrade get grade => score.grade;

  NutritionFacts get total => per100g.scaled(totalGrams / 100);

  /// Valeurs pour une portion, si la recette en donne le nombre.
  NutritionFacts perPortion(int portions) =>
      per100g.scaled(totalGrams / 100 / portions);

  /// Vitamines et minéraux pour une portion.
  Map<Micronutrient, double> microPerPortion(int portions) => {
        for (final e in micro100g.entries)
          e.key: e.value * totalGrams / 100 / portions,
      };
}

/// Produit retenu pour une ligne d'ingrédient, et sa masse en grammes.
class IngredientNutrition {
  const IngredientNutrition(this.code, this.grams);
  final String? code;
  final double grams;

  /// Ligne sans apport à compter (eau, glaçons, épices en traces).
  static const none = IngredientNutrition(null, 0);
  bool get isNone => code == null;
}

class _Food {
  const _Food(this.facts, this.fruitVeg, [this.micro = const {}]);
  final NutritionFacts facts;
  final bool fruitVeg;

  /// Valeurs connues pour 100 g ; une absente est inconnue, pas nulle.
  final Map<Micronutrient, double> micro;
}

class _Extra {
  const _Extra(this.pattern, this.code, this.piece, this.liquid);
  final RegExp pattern;
  final String code;
  final double piece;
  final double liquid;
}

class _Replacement {
  const _Replacement(this.carbonCode, this.pattern, this.code);
  final String carbonCode;
  final RegExp pattern;
  final String code;
}

/// Poids écrit dans la ligne : « d'environ 700 g », « (800 g) », « de 1,5 kg ».
final _statedWeight =
    RegExp(r'(\d+(?:[.,]\d+)?)\s*(kg|kilos?|g|gr|grammes?)\b');
final _leadingCount = RegExp(r'^(\d+(?:[.,]\d+)?)\s');

/// Poids en grammes écrit dans [text] ; avec [skipStart], la quantité en tête
/// de ligne ne compte pas.
double? _weightIn(String text, {required bool skipStart}) {
  for (final m in _statedWeight.allMatches(text)) {
    if (skipStart && m.start == 0) continue;
    final value = double.parse(m[1]!.replaceAll(',', '.'));
    return m[2]!.startsWith('k') ? value * 1000 : value;
  }
  return null;
}

/// Quantité exprimée en volume (« 50 cl de bouillon »).
final _volume = RegExp(
    r'^\d+(?:[.,]\d+)?(?:\s*/\s*\d+)?\s*(l|litres?|dl|cl|ml)\b|\b(verres?|tasses?|bols?)\b');

/// Valeurs nutritionnelles des recettes, d'après la table Ciqual 2025 (ANSES).
///
/// Les ingrédients sont reconnus comme pour le score carbone
/// ([CarbonCalculator]) ; le sel et les bouillons, que le carbone ignore, ont
/// leurs propres règles ici (assets/data/nutrition.json, construit par
/// scripts/nutrition_mapping.py).
class NutritionCalculator {
  NutritionCalculator._(
      this._foods, this._extras, this._replacements, this._ceilings);

  NutritionCalculator.empty() : this._(const {}, const [], const [], const {});

  final Map<String, _Food> _foods;
  final List<_Extra> _extras;
  final List<_Replacement> _replacements;
  final Map<String, double> _ceilings;
  final _cache = <String, IngredientNutrition?>{};

  static NutritionCalculator instance = NutritionCalculator.empty();

  /// Même exigence que le score carbone.
  static const minCoverage = CarbonCalculator.minCoverage;

  /// Part minimale de la masse des ingrédients dont Ciqual donne une vitamine
  /// ou un minéral pour l'afficher. Le reste compte pour 0 : l'estimation
  /// est un minimum, jamais gonflée.
  static const microMinCoverage = 0.9;

  static Future<void> load() async {
    final raw = await rootBundle.loadString('assets/data/nutrition.json');
    instance =
        NutritionCalculator.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  factory NutritionCalculator.fromJson(Map<String, dynamic> json) {
    double number(Object? v) => (v as num?)?.toDouble() ?? 0;
    return NutritionCalculator._(
      {
        for (final e in (json['produits'] as Map<String, dynamic>).entries)
          e.key: _Food(
            NutritionFacts(
              kj: number(e.value['kj']),
              kcal: number(e.value['kcal']),
              proteins: number(e.value['proteines']),
              carbs: number(e.value['glucides']),
              fat: number(e.value['lipides']),
              sugars: number(e.value['sucres']),
              fiber: number(e.value['fibres']),
              saturatedFat: number(e.value['ags']),
              salt: number(e.value['sel']),
            ),
            e.value['fll'] == true,
            {
              for (final m
                  in (e.value['micro'] as Map<String, dynamic>? ?? const {})
                      .entries)
                if (Micronutrient.fromKey(m.key) case final n?)
                  n: number(m.value),
            },
          ),
      },
      [
        for (final x in json['extras'] as List)
          _Extra(RegExp(x[0] as String), x[1] as String, number(x[2]),
              number(x[3])),
      ],
      [
        for (final r in json['remplacements'] as List? ?? const [])
          _Replacement(r[0] as String, RegExp(r[1] as String), r[2] as String),
      ],
      {
        for (final e in (json['plafonds'] as Map<String, dynamic>).entries)
          e.key: number(e.value),
      },
    );
  }

  /// Produit et masse d'une ligne, [IngredientNutrition.none] pour l'eau,
  /// ou `null` si la ligne n'est pas reconnue.
  IngredientNutrition? analyse(String ingredient, {CarbonCalculator? carbon}) {
    final c = carbon ?? CarbonCalculator.instance;
    return _cache.putIfAbsent(ingredient, () {
      final impact = c.analyse(ingredient);
      if (impact == null) return null;
      if (!impact.isNegligible) {
        final text = normalizeIngredient(ingredient);
        var code = impact.code!;
        for (final r in _replacements) {
          if (r.carbonCode == code && r.pattern.hasMatch(text)) {
            code = r.code;
            break;
          }
        }
        var grams = impact.grams;
        // « 1 cuisse de dinde d'environ 700 g » : le poids écrit l'emporte
        // sur le poids moyen d'une pièce.
        if (impact.byPiece) {
          final stated = _weightIn(text, skipStart: true);
          if (stated != null) {
            final count = double.tryParse(
                    _leadingCount.firstMatch(text)?[1]?.replaceAll(',', '.') ??
                        '') ??
                1;
            grams = stated * (count > 1 ? count : 1);
          }
        }
        return _foods.containsKey(code)
            ? IngredientNutrition(code, grams)
            : null;
      }
      final text = mainClause(normalizeIngredient(ingredient));
      for (final extra in _extras) {
        if (!extra.pattern.hasMatch(text)) continue;
        var grams = c.estimateGrams(ingredient, extra.piece);
        if (_volume.hasMatch(text)) grams *= extra.liquid;
        final ceiling = _ceilings[extra.code];
        if (ceiling != null && grams > ceiling) grams = ceiling;
        return IngredientNutrition(extra.code, grams);
      }
      return IngredientNutrition.none;
    });
  }

  /// Valeurs de la recette, ou `null` si trop d'ingrédients sont inconnus.
  RecipeNutrition? evaluate(Iterable<String> ingredientNames,
      {CarbonCalculator? carbon}) {
    var mass = 0.0, fruitVegMass = 0.0, unknownMass = 0.0;
    var sum = const NutritionFacts();
    final microSum = <Micronutrient, double>{};
    final microMass = <Micronutrient, double>{};
    var known = 0, counted = 0;
    for (final name in ingredientNames) {
      final item = analyse(name, carbon: carbon);
      if (item == null) {
        counted++;
        unknownMass +=
            _weightIn(normalizeIngredient(name), skipStart: false) ?? 0;
        continue;
      }
      if (item.isNone) continue;
      counted++;
      known++;
      final food = _foods[item.code]!;
      mass += item.grams;
      if (food.fruitVeg) fruitVegMass += item.grams;
      sum = sum + food.facts.scaled(item.grams / 100);
      for (final m in food.micro.entries) {
        microSum[m.key] = (microSum[m.key] ?? 0) + m.value * item.grams / 100;
        microMass[m.key] = (microMass[m.key] ?? 0) + item.grams;
      }
    }
    if (mass <= 0 || counted == 0) return null;
    final coverage = known / counted;
    if (coverage < minCoverage) return null;
    // « 1 rosbif d'1 kg » inconnu : la note ne décrirait pas le plat.
    if (unknownMass > (1 - minCoverage) * (mass + unknownMass)) return null;
    return RecipeNutrition(
      per100g: sum.scaled(100 / mass),
      totalGrams: mass,
      fruitVegPercent: fruitVegMass / mass * 100,
      coverage: coverage,
      micro100g: {
        for (final n in Micronutrient.values)
          if ((microMass[n] ?? 0) >= microMinCoverage * mass)
            n: microSum[n]! / mass * 100,
      },
    );
  }
}
