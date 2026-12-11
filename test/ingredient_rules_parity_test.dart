// L'app classe elle-même les ingrédients avec les règles exportées par les
// scripts Python. Ce test vérifie qu'elle obtient exactement leurs résultats sur
// toute la base (BDD/, non versionné) : ignoré automatiquement si les fichiers
// attendus sont absents (CI). Pour les produire :
//   python3 scripts/saison_mapping.py && python3 scripts/carbone_mapping.py
import 'dart:convert';
import 'dart:io';

import 'package:eco_diet_v0/services/carbon_calculator.dart';
import 'package:eco_diet_v0/services/season_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic>? _read(String path) {
  final file = File(path);
  return file.existsSync()
      ? jsonDecode(file.readAsStringSync()) as Map<String, dynamic>
      : null;
}

void main() {
  final season = _read('BDD/attendu_saison.json');
  final carbon = _read('BDD/attendu_carbone.json');

  test('saison : mêmes produits que le script pour chaque ligne', () {
    final calendar = SeasonCalendar.fromJson(_read('assets/data/saison.json')!);
    final watch = Stopwatch()..start();
    final differences = [
      for (final MapEntry(key: name, value: expected) in season!.entries)
        if (calendar.productsOf(name).join(',') !=
            (expected as List).join(','))
          '$name : ${calendar.productsOf(name)} au lieu de $expected',
    ];
    // ignore: avoid_print
    print('saison : ${season.length} lignes en ${watch.elapsedMilliseconds} ms');
    expect(differences, isEmpty);
  }, skip: season == null ? 'BDD/ absent' : false);

  test('carbone : même produit et même masse que le script pour chaque ligne',
      () {
    final calculator =
        CarbonCalculator.fromJson(_read('assets/data/carbone.json')!);
    final watch = Stopwatch()..start();
    final differences = <String>[];
    for (final MapEntry(key: name, value: expected) in carbon!.entries) {
      final impact = calculator.analyse(name);
      final ok = switch (expected) {
        null => impact == null || impact.hasUnknownWeight,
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
    // ignore: avoid_print
    print('carbone : ${carbon.length} lignes en ${watch.elapsedMilliseconds} ms');
    expect(differences, isEmpty);
  }, skip: carbon == null ? 'BDD/ absent' : false);
}
