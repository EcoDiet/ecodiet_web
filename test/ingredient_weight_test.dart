// Poids des lignes qui ne sont pas en grammes. Les cas sont partagés avec le
// script (scripts/test_poids_ingredients.py) : les deux doivent être d'accord.
import 'dart:convert';
import 'dart:io';

import 'package:eco_diet_v0/services/carbon_calculator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final calculator = CarbonCalculator.fromJson(
    jsonDecode(File('assets/data/carbone.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final cases =
      jsonDecode(File('test/fixtures/poids_cas.json').readAsStringSync())
          as List;

  for (final [line as String, gross as num?, net as num?] in cases) {
    test('$line : ${gross ?? 'inconnu'} g', () {
      final impact = calculator.analyse(line)!;
      expect(impact.hasUnknownWeight, gross == null);
      expect(impact.isNegligible, isFalse);
      if (gross == null) return;
      expect(impact.grams, closeTo(gross, 0.01));
      expect(impact.netGrams, closeTo(net!, 0.01));
    });
  }
}
