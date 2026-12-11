/// Poids d'une ligne d'ingrédient, d'après la table data/poids_ingredients.csv
/// recopiée dans assets/data/carbone.json. Même logique que `peser` dans
/// scripts/poids_ingredients.py : toute modification doit être faite des deux
/// côtés (test/fixtures/poids_cas.json vérifie qu'ils sont d'accord).
library;

import 'dart:math';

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
final _adjective = RegExp(
    r'^((petite?s?|grande?s?|grosses?|gros|jolie?s?|moyen(ne)?s?|belles?|beaux|bel|beau|bonnes?|bons?) )+');

/// « 700 g », « 1,8 a 2 kg ».
final _written = RegExp(
    r'(\d+(?:[.,]\d+)?)(?:\s*(?:a|et|-)\s*(\d+(?:[.,]\d+)?))?\s*(kg|kilos?|g|gr|grammes?)\b');
final _each = RegExp(r'^[^,;]*\b(chacune?|chaque|pieces?|l unite|l une?)\b');
final _overall = RegExp(r'\b(au total|en tout)\b');

/// « de 200 g » après le nom : le poids d'une pièce.
final _ofBefore = RegExp(r'\b(de|d)( environ)?$');

/// « avec 50 g de beurre », « pour 500 g de viande » : le poids d'autre chose.
final _otherBefore = RegExp(
    r'\b(avec|pour|ou|plus|et|sinon|a defaut|(farci|garni|accompagne)e?s? (de|d))( environ)?$');
final _alternative = RegExp(r'^(ou|sinon|a defaut)\b');
final _of = RegExp(r'^\s*(de |d )?');

const _words = {
  'un': 1, 'une': 1, 'deux': 2, 'trois': 3, 'quatre': 4, 'cinq': 5, //
  'six': 6, 'sept': 7, 'huit': 8, 'neuf': 9, 'dix': 10, 'onze': 11,
  'douze': 12, 'quinze': 15, 'vingt': 20,
};
const _groups = {
  'demi-douzaine': 6, 'demi douzaine': 6, 'dizaine': 10, //
  'douzaine': 12, 'quinzaine': 15, 'vingtaine': 20,
};
const _fractions = {'½': ' 1/2', '¼': ' 1/4', '¾': ' 3/4'};
final _token =
    '(?:\\d+ \\d/\\d|\\d+(?:[.,]\\d+)?(?:/\\d+)?|${_words.keys.join('|')})';
final _group = RegExp('^(?:une )?(${_groups.keys.join('|')}) (?:de |d )?');
final _range =
    RegExp('^($_token)\\s*(?:a|ou|-)\\s*($_token)(?= |\$|(?:kg|g|cl|ml|l)\\b)');
final _single = RegExp('^(\\d+ \\d/\\d|${_words.keys.join('|')}) (?!epices)');

/// « 3 » -> 3, « trois » -> 3, « 1/2 » -> 0,5, « 1 1/2 » -> 1,5.
double _value(String token) {
  final word = _words[token];
  if (word != null) return word.toDouble();
  var total = 0.0;
  for (final part in token.split(' ')) {
    final pieces = part.split('/');
    final bottom = pieces.length > 1 ? _double(pieces[1]) : 1.0;
    total += _double(pieces[0]) / (bottom == 0 ? 1 : bottom);
  }
  return total;
}

/// Écrit en chiffres la quantité en tête de la ligne normalisée [text] :
/// « deux cuisses » -> « 2 cuisses ». Un intervalle donne sa moyenne :
/// « 3 ou 4 cuisses » -> « 3.5 cuisses ».
String simplifyQuantity(String text) {
  var t = text
      .replaceAllMapped(RegExp('[½¼¾]'), (m) => _fractions[m[0]]!)
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  String rewrite(double n, int end) {
    final digits = n
        .toStringAsFixed(4)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
    return '$digits ${t.substring(end).trim()}';
  }

  final group = _group.firstMatch(t);
  if (group != null) return rewrite(_groups[group[1]]!.toDouble(), group.end);
  t = t.replaceFirstMapped(
      RegExp(r'^((?:un |une |\d+ )?)demi-'), (m) => '${m[1]}demi ');
  final range = _range.firstMatch(t);
  if (range != null) {
    final low = _value(range[1]!), high = _value(range[2]!);
    if (low < high) return rewrite((low + high) / 2, range.end);
  }
  final single = _single.firstMatch(t);
  // « un demi poulet » est lu plus loin ; « 1 4/4 » est une taille de boîte.
  if (single != null &&
      !t.substring(single.end).startsWith('demi') &&
      !RegExp(r'(\d)/\1').hasMatch(single[1]!)) {
    return rewrite(_value(single[1]!), single.end);
  }
  return t;
}

double _double(String s) => double.parse(s.replaceAll(',', '.'));

/// (nombre ou `null`, reste) : « 1/2 poulet » -> (0,5, « poulet »).
(double?, String) _quantity(String text) {
  var t = text;
  double? n;
  final number = _number.firstMatch(t);
  if (number != null) {
    n = _double(number[1]!);
    if (number[2] != null) n /= max(1, double.parse(number[2]!));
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
  final RegExp? _cuts, _animals, _boneless, _notMeat, _ofAnimal;
  final double _maxCount;

  const WeightTable._(
      this._units,
      this._entries,
      this._drizzle,
      this._cuts,
      this._animals,
      this._boneless,
      this._notMeat,
      this._ofAnimal,
      this._maxCount);

  const WeightTable.empty()
      : this._(const [], const [], null, null, null, null, null, null, 100);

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
      RegExp(json['sans_viande'] as String),
      RegExp('^ (de |d )(\\w+ )?${json['animaux']}'),
      number(json['nombre_max']),
    );
  }

  /// Entrée de la table au début de [rest], l'expression la plus longue
  /// d'abord. « tomates cerises » n'est pas une « tomate » : une entrée plus
  /// courte que le texte [rule] reconnu par la règle du produit est écartée.
  /// « pilon de dinde » n'est pas non plus le « pilon » (de poulet).
  _Entry? _entry(String rest, String rule, {bool cutsOnly = false}) {
    for (final text in [rest, rest.replaceFirst(_adjective, '')]) {
      for (final e in _entries) {
        if (cutsOnly && (e.whole || e.measure)) continue;
        final m = e.pattern.firstMatch(text);
        if (m == null) continue;
        // « 5 noix » : le fruit, pas la mesure (« 1 noix de beurre »).
        if (e.measure && m[0] == rule) continue;
        if (e.measure ||
            (m.end >= rule.length &&
                !_ofAnimal!.hasMatch(text.substring(m.end)))) {
          return e;
        }
      }
    }
    return null;
  }

  /// Vrai si [text] nomme une viande : sans produit associé (« 1 canette »),
  /// l'estimation du plat serait trompeuse.
  bool namesMeat(String text) =>
      (_animals?.hasMatch(text) ?? false) && !_notMeat!.hasMatch(text);

  /// (suite, parenthèse) de la ligne après sa partie principale [main], sans
  /// les alternatives.
  (String, String) _after(String text, String main) {
    final after = text.substring(main.length).trim();
    if (!after.startsWith('(')) return ('', '');
    final close = after.indexOf(')');
    final aside = after.substring(1, close < 0 ? null : close).trim();
    final rest = close < 0 ? '' : after.substring(close + 1);
    return (
      rest.split(RegExp(r'\(| ou ')).first.trim(),
      _alternative.hasMatch(aside) ? '' : aside,
    );
  }

  /// Masse écrite après la quantité (« d'environ 700 g », « (1 kg) »).
  /// [expected] : poids habituel d'une pièce, 0 si inconnu.
  double? _writtenWeight(
      String outside, String aside, double count, double expected) {
    for (final (text, inside) in [(outside, false), (aside, true)]) {
      for (final m in _written.allMatches(text)) {
        final before = text.substring(0, m.start).trimRight();
        final after = text.substring(m.end);
        if (_otherBefore.hasMatch(before) ||
            (inside && RegExp(r'^ (de|d) ').hasMatch(after))) {
          continue;
        }
        var value = _double(m[1]!);
        if (m[2] != null) value = (value + _double(m[2]!)) / 2;
        if (m[3]!.startsWith('k')) value *= 1000;
        if (value <= 0) continue;
        if (_overall.hasMatch(text)) return value;
        if (_each.hasMatch(after) || (!inside && _ofBefore.hasMatch(before))) {
          return value * count;
        }
        // « 6 cuisses, environ 1 kg » : total ou pièce, selon le plus
        // vraisemblable.
        if (expected > 0 && count > 0) {
          double gap(double grams) => log(grams / (count * expected)).abs();
          return gap(value * count) < gap(value) ? value * count : value;
        }
        return value;
      }
    }
    return null;
  }

  /// Masse de la ligne [text], normalisée puis passée par [simplifyQuantity], ou `null` pour un morceau de viande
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
    final (after, aside) = _after(text, main);
    final outside = '$rest $after'.trim();
    final boneless = _boneless?.hasMatch('$outside $aside') ?? false;
    // Poids écrit dans la ligne : avec les os, sauf « désossé ».
    Weight written(double gross, [_Entry? e]) => (
          gross: gross,
          net: e == null || boneless ? gross : gross * e.net / e.gross,
        );

    final simple = rest.replaceFirst(_adjective, '');
    for (final (unit, grams) in _units) {
      final m = unit.firstMatch(simple);
      if (m == null) continue;
      // « 1 kg de cuisses » a des os ; « 1 kg de poulet », on ne sait pas.
      final product = simple.substring(m.end).replaceFirst(_of, '');
      return written((n ?? 1) * grams, _entry(product, rule, cutsOnly: true));
    }
    // « 400 poitrine de porc » : le « g » a été oublié.
    if (n != null && n >= _maxCount) return written(n);
    final count = n ?? 1;
    final entry = _entry(rest, rule);
    final grams = _writtenWeight(outside, aside, count, entry?.gross ?? piece);
    if (grams != null) return written(grams, entry);
    // « poulet » sans quantité : sûrement pas l'animal entier.
    if (entry != null &&
        !(n == null && entry.whole && entry.net < entry.gross)) {
      return (gross: count * entry.gross, net: count * entry.net);
    }
    if (_drizzle case (final pattern, final grams)
        when pattern.hasMatch(simple)) {
      return written(count * grams);
    }
    final cut = _cuts?.firstMatch(simple)?[1];
    // Le poids de la règle ne vaut que pour ce morceau de cet animal.
    if (cut != null &&
        _animals!.hasMatch(simple) &&
        (piece == 0 ||
            !rule.contains(cut.replaceFirst(RegExp(r's$'), '')) ||
            !_animals!.hasMatch(rule))) {
      return null;
    }
    return written(
        count * (piece != 0 ? piece : (n == null ? bulk : fallback)));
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
