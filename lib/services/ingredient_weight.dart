/// Poids d'une ligne d'ingrédient, d'après la table data/poids_ingredients.csv
/// recopiée dans assets/data/carbone.json. Même logique que `peser` dans
/// scripts/poids_ingredients.py : toute modification doit être faite des deux
/// côtés (test/fixtures/poids_cas.json vérifie qu'ils sont d'accord).
library;

import 'ingredient_text.dart';

/// Masse en grammes : [gross] avec les os, [net] sans.
typedef Weight = ({double gross, double net});

class _Entry {
  final RegExp pattern;
  final double gross, net;

  /// La pièce entière (« 1 poulet »), pas un morceau.
  final bool whole;

  /// Mesure de cuisine valable pour tout ingrédient (« 1 pincée »).
  final bool measure;

  const _Entry(this.pattern, this.gross, this.net, this.whole, this.measure);
}

final _number = RegExp(r'^(\d+(?:[.,]\d+)?)(?:\s*/\s*(\d+))?\s*');
final _one = RegExp(r'^(un|une) ');
final _half = RegExp(r'^(demi|une demie?) ');
final _adjective =
    RegExp(r'^(petite?s?|grosse?s?|belles?|bonnes?|bon|beau|gros) ');

/// « 700 g », « 1,8 a 2 kg ».
final _written = RegExp(
    r'(\d+(?:[.,]\d+)?)(?:\s*(?:a|et|-)\s*(\d+(?:[.,]\d+)?))?\s*(kg|kilos?|g|gr|grammes?)\b');
final _each = RegExp(r'^\s*(chacune?|l une?|(la |par )?piece)\b');
final _of = RegExp(r'^\s*(de |d )?');

double _double(String s) => double.parse(s.replaceAll(',', '.'));

/// (nombre ou `null`, reste) : « 1/2 poulet » -> (0,5, « poulet »).
(double?, String) _quantity(String text) {
  var t = text;
  double? n;
  final number = _number.firstMatch(t);
  if (number != null) {
    n = _double(number[1]!);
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
  return (n, t);
}

class WeightTable {
  final List<(RegExp, double)> _units;
  final List<_Entry> _entries;
  final (RegExp, double)? _drizzle;
  final RegExp? _cuts, _animals, _boneless;
  final double _maxCount;

  const WeightTable._(this._units, this._entries, this._drizzle, this._cuts,
      this._animals, this._boneless, this._maxCount);

  const WeightTable.empty()
      : this._(const [], const [], null, null, null, null, 100);

  factory WeightTable.fromJson(Map<String, dynamic> json) {
    double number(Object? v) => (v as num).toDouble();
    final drizzle = json['filet'] as List;
    return WeightTable._(
      [
        for (final u in json['unites'] as List)
          (RegExp('^(?:${u[0]})\\b'), number(u[1])),
      ],
      [
        for (final e in json['poids'] as List)
          _Entry(RegExp('^${e[0]}'), number(e[1]), number(e[2]), e[3] as bool,
              e[4] as bool),
      ],
      (RegExp('^${drizzle[0]}'), number(drizzle[1])),
      RegExp('^${json['morceaux']}'),
      RegExp(json['animaux'] as String),
      RegExp(json['sans_os'] as String),
      number(json['nombre_max']),
    );
  }

  /// Entrée de la table au début de [rest], l'expression la plus longue
  /// d'abord. « tomates cerises » n'est pas une « tomate » : une entrée plus
  /// courte que le texte [rule] reconnu par la règle du produit est écartée.
  _Entry? _entry(String rest, String rule, {bool cutsOnly = false}) {
    for (final text in [rest, rest.replaceFirst(_adjective, '')]) {
      for (final e in _entries) {
        if (cutsOnly && (e.whole || e.measure)) continue;
        final m = e.pattern.firstMatch(text);
        if (m != null && (e.measure || m.end >= rule.length)) return e;
      }
    }
    return null;
  }

  /// Masse écrite après la quantité (« d'environ 700 g », « (1 kg) »).
  double? _writtenWeight(String rest, String after, double count) {
    var aside = '';
    if (after.startsWith('(')) {
      aside = after.substring(1).split(')').first.trim();
      if (aside.startsWith('ou ')) aside = '';
    }
    for (final (text, inside) in [(rest, false), (aside, true)]) {
      final m = _written.firstMatch(text);
      if (m == null) continue;
      var value = _double(m[1]!);
      if (m[2] != null) value = (value + _double(m[2]!)) / 2;
      if (m[3]!.startsWith('k')) value *= 1000;
      final each = !inside || _each.hasMatch(text.substring(m.end));
      return value * (each ? count : 1);
    }
    return null;
  }

  /// Masse de la ligne normalisée [text], ou `null` pour un morceau de viande
  /// de poids inconnu. [rule] : texte reconnu par la règle du produit ;
  /// [piece] : son poids par pièce, 0 sans ; [fallback] et [bulk] : poids par
  /// défaut avec et sans nombre.
  Weight? weigh(
    String text, {
    required String rule,
    required double piece,
    required double fallback,
    required double bulk,
  }) {
    final main = mainClause(text);
    final (n, rest) = _quantity(main);
    final boneless = _boneless?.hasMatch(text) ?? false;
    Weight pair(double gross, [_Entry? e]) => (
          gross: gross,
          net: e == null || boneless ? gross : gross * e.net / e.gross,
        );

    final simple = rest.replaceFirst(_adjective, '');
    for (final (unit, grams) in _units) {
      final m = unit.firstMatch(simple);
      if (m == null) continue;
      // « 1 kg de cuisses » a des os ; « 1 kg de poulet », on ne sait pas.
      final product = simple.substring(m.end).replaceFirst(_of, '');
      return pair((n ?? 1) * grams, _entry(product, rule, cutsOnly: true));
    }
    // « 400 poitrine de porc » : le « g » a été oublié.
    if (n != null && n >= _maxCount) return pair(n);
    final count = n ?? 1;
    final entry = _entry(rest, rule);
    final written =
        _writtenWeight(rest, text.substring(main.length).trim(), count);
    if (written != null) return pair(written, entry);
    if (entry != null) return pair(count * entry.gross, entry);
    if (_drizzle case (final pattern, final grams)
        when pattern.hasMatch(simple)) {
      return pair(count * grams);
    }
    final cut = _cuts?.firstMatch(simple)?[1];
    if (cut != null &&
        !rule.contains(cut.replaceFirst(RegExp(r's+$'), '')) &&
        _animals!.hasMatch(simple)) {
      return null;
    }
    return pair(count * (piece != 0 ? piece : (n == null ? bulk : fallback)));
  }

  /// Masse d'une ligne d'après les unités et les mesures de cuisine seulement,
  /// sinon [piece] grammes par pièce (sel, bouillons).
  double measure(String text, double piece) {
    final (n, rest) = _quantity(mainClause(text));
    final simple = rest.replaceFirst(_adjective, '');
    for (final (unit, grams) in _units) {
      if (unit.hasMatch(simple)) return (n ?? 1) * grams;
    }
    for (final t in [rest, simple]) {
      for (final e in _entries) {
        if (e.measure && e.pattern.hasMatch(t)) return (n ?? 1) * e.gross;
      }
    }
    return (n ?? 1) * piece;
  }
}
