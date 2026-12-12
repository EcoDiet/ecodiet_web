import 'dart:convert';

import 'package:eco_diet_v0/pages/recipe_infos/recipe_info_widgets.dart';
import 'package:eco_diet_v0/pages/recipe_infos_page.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _phone = Size(375, 812);
const _desktop = Size(1280, 800);

/// Ouvre la fiche d'une recette dont la base renvoie ces [allergens].
Future<void> _openRecipe(
  WidgetTester tester,
  Size size,
  List<String> allergens,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final row = {
    'recette_id': 'r1',
    'titre': 'Nouilles sautées',
    'photo': '',
    'etapes': "['Cuire']",
    'duree_minute': 20,
    'temps_bin_id': 1,
    'ingredients': <Object>[],
    'equipements': <Object>[],
    'allergenes': [
      for (final (i, label) in allergens.indexed)
        {'allergene_id': i + 1, 'libelle': label},
    ],
    'occasions': [
      {'occasion_id': 1, 'libelle': 'noel'},
    ],
    'regime': {'regime_id': 4, 'libelle': 'vegetarian'},
    'type_plat': {'type_plat_id': 1, 'libelle': 'plat_principal'},
  };
  final api = EcoDietApi()
    ..configureSupabase(
      url: 'https://projet.supabase.test',
      anonKey: 'cle-publique',
      client: MockClient((_) async => http.Response.bytes(
            utf8.encode(jsonEncode([row])),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          )),
    );
  addTearDown(() => api.configureSupabase(url: '', anonKey: ''));

  await tester.pumpWidget(const MaterialApp(home: RecipeInfosPage(id: 'r1')));
  await tester.pumpAndSettle();
}

/// Allergènes écrits dans les pastilles de la fiche, dans l'ordre.
List<String> _shownAllergens(WidgetTester tester) => [
      for (final chip in tester.widgetList<MetaChip>(find.byType(MetaChip)))
        if (chip.label == 'Allergène') chip.value,
    ];

void main() {
  for (final (name, size) in [
    ('téléphone', _phone),
    ('ordinateur', _desktop)
  ]) {
    group('fiche recette, $name', () {
      testWidgets('montre tous les allergènes', (tester) async {
        await _openRecipe(tester, size, ['gluten', 'fruits_a_coque', 'oeuf']);
        expect(_shownAllergens(tester), ['Gluten', 'Fruits à coque', 'Œuf']);
      });

      testWidgets('ne répète pas un allergène, ignore un libellé vide',
          (tester) async {
        await _openRecipe(
            tester, size, ['fruits_a_coque', ' ', 'Fruits a coque', 'soja']);
        expect(_shownAllergens(tester), ['Fruits à coque', 'Soja']);
      });

      testWidgets('sans allergène : aucune pastille « Allergène »',
          (tester) async {
        await _openRecipe(tester, size, []);
        expect(_shownAllergens(tester), isEmpty);
        expect(find.byType(MetaChip), findsNWidgets(3));
      });
    });
  }

  testWidgets('ordinateur : aucune pastille ne sort de la colonne de gauche',
      (tester) async {
    await _openRecipe(tester, _desktop,
        ['gluten', 'fruits_a_coque', 'oeuf', 'lactose', 'crustaces', 'soja']);
    final column = tester.getRect(find.byType(RecipeImage));
    final chips = find.byType(MetaChip);
    expect(chips, findsNWidgets(9));
    for (var i = 0; i < 9; i++) {
      final chip = tester.getRect(chips.at(i));
      expect(chip.left, greaterThanOrEqualTo(column.left));
      expect(chip.right, lessThanOrEqualTo(column.right));
    }
  });
}
