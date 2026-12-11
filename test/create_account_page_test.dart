import 'dart:convert';

import 'package:eco_diet_v0/pages/create_account/onboarding_options.dart';
import 'package:eco_diet_v0/pages/create_account_page.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late Map<String, dynamic>? registered;

  setUp(() {
    registered = null;
    EcoDietApi()
      ..configureDataBridge(
        enabled: true,
        baseUrl: 'https://bridge.example.test',
        authUrl: 'https://auth.example.test/',
      )
      ..authHttpClient = MockClient((request) async {
        if (request.url.path.endsWith('-available')) {
          return http.Response('{"available":true}', 200);
        }
        registered = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response('{"error":"refus de test"}', 400);
      });
  });

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  /// Remplit l'étape du compte ; l'étape suivante est affichée au retour.
  Future<void> createAccount(WidgetTester tester) async {
    tester.view.physicalSize = const Size(700, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: CreateAccountPage()));
    final values = [
      'Ana', 'Test', 'ana@example.test', 'ana_test', 'Motdepasse1', 'Motdepasse1', //
    ];
    for (final (i, value) in values.indexed) {
      await tester.enterText(find.byType(TextField).at(i), value);
    }
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tap(tester, 'Continuer');
  }

  final target = find.text('Poids cible (kg)');

  testWidgets('l’objectif est demandé avant les mensurations', (tester) async {
    await createAccount(tester);
    expect(onboardingStepTitles.sublist(1, 3), ['Mon objectif', 'Mon profil']);
    expect(find.text('Perdre du poids'), findsOneWidget);
    await tap(tester, 'Perdre du poids');
    await tap(tester, 'Continuer');
    expect(find.text('Taille (cm)'), findsOneWidget);
    await tap(tester, 'Continuer');
    expect(find.text('Omnivore'), findsOneWidget);
  });

  testWidgets('poids cible : seulement pour la perte de poids', (tester) async {
    await createAccount(tester);
    for (final (goal, shown) in [
      ('Perdre du poids', true),
      ('Maintenir mon poids', false),
      ('Prendre de la masse', false),
      ('Manger équilibré', false),
      ('Réduire mon empreinte carbone', false),
    ]) {
      await tap(tester, goal);
      await tap(tester, 'Continuer');
      expect(target, shown ? findsOneWidget : findsNothing, reason: goal);
      await tester.tap(find.byIcon(Icons.arrow_back_ios));
      await tester.pumpAndSettle();
    }
  });

  for (final (goal, sent) in [
    ('Perdre du poids', 60.0),
    ('Manger équilibré', null),
  ]) {
    testWidgets('poids cible saisi puis objectif « $goal » : envoie $sent',
        (tester) async {
      await createAccount(tester);
      await tap(tester, 'Perdre du poids');
      await tap(tester, 'Continuer');
      await tester.enterText(find.byType(TextField).last, '60');
      await tester.tap(find.byIcon(Icons.arrow_back_ios));
      await tester.pumpAndSettle();
      await tap(tester, goal);
      await tap(tester, 'Continuer');
      await tap(tester, 'Continuer');
      await tap(tester, 'Omnivore');
      await tap(tester, 'Continuer');
      await tester.tap(find.text('Aucune, continuer'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Passer et terminer l\'inscription'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(registered, isNotNull);
      expect(registered!['poids_cible_kg'], sent);
    });
  }
}
