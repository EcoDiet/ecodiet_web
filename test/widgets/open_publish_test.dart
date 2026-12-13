import 'package:eco_diet_v0/widgets/recipe/open_publish.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_account.dart';

// Publier demande d'abord un pseudo public ; la réponse dit si la page s'est
// ouverte, pour recharger au retour.

void main() {
  late List<bool> answers;

  Future<void> open(WidgetTester tester, FakeAccount account) async {
    answers = [];
    await account.signIn(tester);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => answers.add(await openPublish(context)),
            child: const Text('Publier'),
          ),
        ),
      ),
      routes: {'/publish': (_) => const Scaffold(body: Text('formulaire'))},
    ));
    await tester.tap(find.text('Publier'));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
  }

  testWidgets('avec un pseudo : le formulaire, puis vrai au retour',
      (tester) async {
    await open(
        tester,
        FakeAccount()
          ..publicProfile = {'user_id': fakeAccountId, 'pseudo': 'camille'});
    expect(find.text('formulaire'), findsOneWidget);
    expect(answers, isEmpty, reason: 'pas avant le retour');
    await back(tester);
    expect(answers, [true]);
  });

  testWidgets('sans pseudo : demandé ; « Annuler » ne publie pas',
      (tester) async {
    await open(tester, FakeAccount());
    expect(
        find.text('Tes recettes seront signées de ton pseudo : '
            'choisis-le avant de publier.'),
        findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('formulaire'), findsNothing);
    expect(answers, [false]);
  });

  testWidgets('sans pseudo : une fois choisi, le formulaire', (tester) async {
    await open(tester, FakeAccount());
    await tester.enterText(find.byType(TextField).first, 'camille');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.text('formulaire'), findsOneWidget);
  });

  testWidgets('profil illisible : le dit, sans ouvrir le formulaire',
      (tester) async {
    await open(tester, FakeAccount()..publicProfileReadable = false);
    expect(find.text('Profil indisponible : vérifie ta connexion.'),
        findsOneWidget);
    expect(find.text('formulaire'), findsNothing);
    expect(answers, [false]);
  });
}
