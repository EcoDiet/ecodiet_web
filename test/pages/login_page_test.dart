import 'dart:async';

import 'package:eco_diet_v0/pages/login/login_page.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/widgets/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../helpers/fake_account.dart';
import '../helpers/screen.dart';

// La page de connexion, sur un faux Supabase. Les échanges avec le serveur
// sont couverts par `ecodiet_api_test.dart`.

const _devices = [
  ('téléphone', Size(400, 900)),
  ('ordinateur', Size(1400, 1000)),
];

/// Ouvre la connexion ; les autres pages sont remplacées par leur adresse.
Future<void> _open(WidgetTester tester, FakeAccount account,
    {Size size = const Size(400, 900)}) async {
  setScreenSize(tester, size);
  account.connect(tester);
  await tester.pumpWidget(MaterialApp(
    // La police de l'app : celle des tests, très large, fausse les mesures.
    theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
    home: const LoginPage(),
    onGenerateRoute: (settings) => MaterialPageRoute<void>(
      builder: (_) => Scaffold(body: Text('page ${settings.name}')),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String text) =>
    tapAndSettle(tester, find.text(text));

Finder _field(String label) => find.descendant(
    of: find.widgetWithText(AppTextField, label),
    matching: find.byType(TextField));

Future<void> _signIn(WidgetTester tester, String email, String password) async {
  await tester.enterText(_field('E-mail'), email);
  await tester.enterText(_field('Mot de passe'), password);
  await _tap(tester, 'Se connecter');
}

void main() {
  for (final (device, size) in _devices) {
    testWidgets('connexion réussie, $device : l accueil remplace la page',
        (tester) async {
      await _open(tester, FakeAccount(), size: size);
      expect(tester.takeException(), isNull);
      await _signIn(tester, ' camille@exemple.fr ', 'secret123');
      expect(find.text('page /home'), findsOneWidget);
      expect(EcoDietApi().isLoggedIn, isTrue);
      expect(EcoDietApi().currentUser?.firstName, 'Camille');
      // « Retour » ne ramène pas à la connexion.
      expect(tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
          isFalse);
    });

    testWidgets('connexion refusée, $device : le dit, puis on réessaie',
        (tester) async {
      final account = FakeAccount()..loginRefusal = 'invalid_credentials';
      await _open(tester, account, size: size);
      await _signIn(tester, 'camille@exemple.fr', 'erreur');
      const refusal = 'Erreur lors de la connexion : identifiants invalides.';
      expect(find.text(refusal), findsOneWidget);
      expect(find.text('page /home'), findsNothing);
      expect(EcoDietApi().isLoggedIn, isFalse);
      // L'e-mail saisi reste.
      expect(find.text('camille@exemple.fr'), findsOneWidget);

      account.loginRefusal = null;
      await _signIn(tester, 'camille@exemple.fr', 'secret123');
      expect(find.text('page /home'), findsOneWidget);
    });
  }

  testWidgets('e-mail pas encore confirmé : son message', (tester) async {
    await _open(tester, FakeAccount()..loginRefusal = 'email_not_confirmed');
    await _signIn(tester, 'camille@exemple.fr', 'secret123');
    expect(find.textContaining('pas encore confirmée'), findsOneWidget);
  });

  for (final (reason, email, password) in [
    ('sans rien', '', ''),
    ('sans e-mail', '', 'secret123'),
    ('avec un e-mail fait d espaces', '   ', 'secret123'),
    ('sans mot de passe', 'camille@exemple.fr', ''),
  ]) {
    testWidgets('$reason : « Remplis tous les champs »', (tester) async {
      await _open(tester, FakeAccount());
      await _signIn(tester, email, password);
      expect(find.text('Remplis tous les champs'), findsOneWidget);
      expect(find.text('page /home'), findsNothing);
      expect(EcoDietApi().isLoggedIn, isFalse);
    });
  }

  testWidgets('le message disparaît à l essai suivant', (tester) async {
    await _open(
        tester, FakeAccount()..loginRefusal = 'over_request_rate_limit');
    await _tap(tester, 'Se connecter');
    expect(find.text('Remplis tous les champs'), findsOneWidget);
    await _signIn(tester, 'camille@exemple.fr', 'secret123');
    expect(find.text('Remplis tous les champs'), findsNothing);
    expect(find.text('Trop de demandes : réessaie dans quelques minutes.'),
        findsOneWidget);
  });

  testWidgets('pendant l attente : ancien message effacé, bouton inactif',
      (tester) async {
    final account = FakeAccount();
    await _open(tester, account);
    await _tap(tester, 'Se connecter');
    expect(find.text('Remplis tous les champs'), findsOneWidget);

    final hold = account.hold = Completer<void>();
    await tester.enterText(_field('E-mail'), 'camille@exemple.fr');
    await tester.enterText(_field('Mot de passe'), 'secret123');
    await tester.tap(find.text('Se connecter'));
    await tester.pump();
    expect(find.text('Remplis tous les champs'), findsNothing);
    expect(find.text('Se connecter'), findsNothing);
    final waiting = find.ancestor(
        of: find.text('Connexion…'),
        matching: find.bySubtype<ButtonStyleButton>());
    expect(tester.widget<ButtonStyleButton>(waiting).enabled, isFalse);
    expect(find.text('page /home'), findsNothing);

    hold.complete();
    await tester.pumpAndSettle();
    expect(find.text('page /home'), findsOneWidget);
  });

  testWidgets('page quittée pendant l attente : aucune erreur', (tester) async {
    final account = FakeAccount();
    await _open(tester, account);
    final hold = account.hold = Completer<void>();
    await tester.enterText(_field('E-mail'), 'camille@exemple.fr');
    await tester.enterText(_field('Mot de passe'), 'secret123');
    await tester.tap(find.text('Se connecter'));
    await tester.pump();
    unawaited(tester
        .state<NavigatorState>(find.byType(Navigator))
        .pushReplacement(MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('autre page')))));
    await tester.pumpAndSettle();
    hold.complete();
    await tester.pumpAndSettle();
    expect(find.text('autre page'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (device, size) in [
    ('petit téléphone', const Size(320, 480)),
    ('ordinateur bas', const Size(800, 400)),
  ]) {
    testWidgets('texte doublé et erreur affichée, $device : rien ne déborde',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _open(tester, FakeAccount(), size: size);
      await tester.ensureVisible(find.text('Se connecter'));
      await _tap(tester, 'Se connecter');
      expect(find.text('Remplis tous les champs'), findsOneWidget);
      await tester.ensureVisible(find.text('Mot de passe oublié\u00a0?'));
      await _tap(tester, 'Mot de passe oublié\u00a0?');
      expect(find.text('Envoyer le lien'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  // Avec le remplissage automatique de Flutter, le navigateur perd les lettres
  // tapées après « Afficher », ou les écrit dans l'autre champ. Invisible ici :
  // à refaire à la main dans un navigateur si ce réglage change.
  testWidgets('remplissage automatique coupé sur les deux champs',
      (tester) async {
    await _open(tester, FakeAccount());
    for (final label in ['E-mail', 'Mot de passe']) {
      expect(tester.widget<TextField>(_field(label)).autofillHints, isNull);
    }
  });

  testWidgets('mot de passe masqué, affiché à la demande', (tester) async {
    await _open(tester, FakeAccount());
    bool hidden() =>
        tester.widget<TextField>(_field('Mot de passe')).obscureText;
    expect(hidden(), isTrue);
    await _tap(tester, 'Afficher');
    expect(hidden(), isFalse);
    await _tap(tester, 'Masquer');
    expect(hidden(), isTrue);
  });

  testWidgets('« Créer un compte » ouvre l inscription', (tester) async {
    await _open(tester, FakeAccount());
    await _tap(tester, 'Créer un compte');
    expect(find.text('page /create_account'), findsOneWidget);
  });

  testWidgets('« Mot de passe oublié » reprend l e-mail saisi', (tester) async {
    await _open(tester, FakeAccount());
    await tester.enterText(_field('E-mail'), 'camille@exemple.fr');
    await _tap(tester, 'Mot de passe oublié ?');
    expect(find.text('Envoyer le lien'), findsOneWidget);
    // Sur la page et dans la fenêtre.
    expect(find.text('camille@exemple.fr'), findsNWidgets(2));
  });
}
