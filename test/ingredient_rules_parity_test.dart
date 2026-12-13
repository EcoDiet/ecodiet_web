// L'app classe elle-même les ingrédients avec les règles exportées par les
// scripts Python. Ce test vérifie qu'elle obtient exactement leurs résultats :
// - partout, sur un petit échantillon versionné. Pour le refaire :
//     python3 scripts/echantillon_ingredients.py
// - sur toute la base (BDD/, non versionné) : ignoré automatiquement si les
//   fichiers attendus sont absents (CI). Pour les produire :
//     python3 scripts/saison_mapping.py && python3 scripts/carbone_mapping.py
import 'dart:convert';
import 'dart:io';

import 'package:eco_diet_v0/services/carbon_calculator.dart';
import 'package:eco_diet_v0/services/ingredient_text.dart';
import 'package:eco_diet_v0/services/season_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic>? _read(String path) {
  final file = File(path);
  return file.existsSync()
      ? jsonDecode(file.readAsStringSync()) as Map<String, dynamic>
      : null;
}

/// Lignes que l'app ne relie pas aux mêmes produits de saison que le script.
List<String> _seasonDifferences(Map<String, dynamic> expectedByLine) {
  final calendar = SeasonCalendar.fromJson(_read('assets/data/saison.json')!);
  return [
    for (final MapEntry(key: name, value: expected) in expectedByLine.entries)
      if (calendar.productsOf(name).join(',') != (expected as List).join(','))
        '$name : ${calendar.productsOf(name)} au lieu de $expected',
  ];
}

/// Lignes auxquelles l'app ne donne pas le produit et la masse du script :
/// `null` inconnu, 0 négligeable, sinon `[grammes, code]`.
List<String> _carbonDifferences(Map<String, dynamic> expectedByLine) {
  final calculator =
      CarbonCalculator.fromJson(_read('assets/data/carbone.json')!);
  final differences = <String>[];
  for (final MapEntry(key: name, value: expected) in expectedByLine.entries) {
    final impact = calculator.analyse(name);
    final ok = switch (expected) {
      null => impact == null,
      0 => impact?.isNegligible ?? false,
      [final num grams, final String code] => impact != null &&
          impact.code == code &&
          (impact.grams - grams).abs() < 0.001,
      _ => false,
    };
    if (!ok) {
      differences.add('$name : ${impact?.code} ${impact?.grams} '
          'au lieu de $expected');
    }
  }
  return differences;
}

void main() {
  group('échantillon versionné', () {
    final sample = _read('test/data/ingredients_attendus.json')!;

    /// Résultat attendu de chaque ligne pour [key].
    Map<String, dynamic> expected(String key) => {
          for (final MapEntry(key: name, :value) in sample.entries)
            name: (value as Map<String, dynamic>)[key],
        };

    test('il contient tous les cas : relié, négligeable, inconnu', () {
      final carbon = expected('carbone').values;
      expect(carbon.whereType<List<dynamic>>(), isNotEmpty);
      expect(carbon, contains(0));
      expect(carbon, contains(null));
      final season = expected('saison').values.cast<List<dynamic>>();
      expect(season.any((products) => products.isEmpty), isTrue);
      expect(season.any((products) => products.length > 1), isTrue);
    });

    test('texte : même normalisation que le script pour chaque ligne', () {
      final normalized = expected('normalise'), main = expected('principal');
      final differences = <String>[];
      for (final name in sample.keys) {
        final text = normalizeIngredient(name), clause = mainClause(text);
        if (text != normalized[name] || clause != main[name]) {
          differences.add('$name : « $text », « $clause » au lieu de '
              '« ${normalized[name]} », « ${main[name]} »');
        }
      }
      expect(differences, isEmpty);
    });

    test('saison : mêmes produits que le script pour chaque ligne', () {
      expect(_seasonDifferences(expected('saison')), isEmpty);
    });

    test('carbone : même produit et même masse que le script pour chaque ligne',
        () {
      expect(_carbonDifferences(expected('carbone')), isEmpty);
    });
  });

  group('toute la base', () {
    final season = _read('BDD/attendu_saison.json');
    final carbon = _read('BDD/attendu_carbone.json');

    test('saison : mêmes produits que le script pour chaque ligne', () {
      final watch = Stopwatch()..start();
      final differences = _seasonDifferences(season!);
      // ignore: avoid_print
      print(
          'saison : ${season.length} lignes en ${watch.elapsedMilliseconds} ms');
      expect(differences, isEmpty);
    }, skip: season == null ? 'BDD/ absent' : false);

    test('carbone : même produit et même masse que le script pour chaque ligne',
        () {
      final watch = Stopwatch()..start();
      final differences = _carbonDifferences(carbon!);
      // ignore: avoid_print
      print(
          'carbone : ${carbon.length} lignes en ${watch.elapsedMilliseconds} ms');
      expect(differences, isEmpty);
    }, skip: carbon == null ? 'BDD/ absent' : false);
  });
}
