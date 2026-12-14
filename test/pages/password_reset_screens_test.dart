// Écrans « Mot de passe oublié » et « Nouveau mot de passe ». Les échanges
// avec Supabase sont vérifiés dans ecodiet_api_test.dart ; ici, une
// fausse API retient ce que les écrans lui demandent.
import 'dart:async';

import 'package:eco_diet_v0/pages/login/password_reset_dialog.dart';
import 'package:eco_diet_v0/pages/login/reset_password_page.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApi implements EcoDietApi {
  final resetRequests = <String>[];
  final confirmations = <(String, String)>[];

  /// Retient les réponses.
  Completer<void>? hold;

  @override
  Future<String?> requestPasswordReset(String email) async {
    resetRequests.add(email);
    await hold?.future;
    return null;
  }

  @override
  Future<String?> confirmPasswordReset(String token, String password) async {
    confirmations.add((token, password));
    await hold?.future;
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  testWidgets('fenêtre « Mot de passe oublié » : envoi puis confirmation',
      (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showPasswordResetDialog(context,
              initialEmail: 'ana@b.fr', api: api),
          child: const Text('ouvrir'),
        ),
      ),
    ));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Envoyer le lien'));
    await tester.pumpAndSettle();

    expect(find.textContaining('un e-mail vient de partir'), findsOneWidget);
    expect(api.resetRequests, ['ana@b.fr']);
  });

  testWidgets('page du nouveau mot de passe : contrôles puis envoi',
      (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(
        MaterialApp(home: ResetPasswordPage(token: 'jeton', api: api)));

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'court');
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    expect(find.text('Au moins 8 caractères.'), findsOneWidget);

    await tester.enterText(fields.at(0), 'nouveau-mdp');
    await tester.enterText(fields.at(1), 'autre-mdp');
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    expect(
        find.text('Les deux mots de passe sont différents.'), findsOneWidget);
    expect(api.confirmations, isEmpty);

    await tester.enterText(fields.at(1), 'nouveau-mdp');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Mot de passe enregistré'), findsOneWidget);
    expect(api.confirmations, [('jeton', 'nouveau-mdp')]);
  });

  testWidgets('nouveau mot de passe : espaces retirés, comme à la connexion',
      (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(
        MaterialApp(home: ResetPasswordPage(token: 'jeton', api: api)));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), ' nouveau-mdp ');
    await tester.enterText(fields.at(1), 'nouveau-mdp');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(api.confirmations, [('jeton', 'nouveau-mdp')]);
  });

  testWidgets('Entrée deux fois pendant l\'attente : une seule demande',
      (tester) async {
    final api = _FakeApi()..hold = Completer<void>();
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showPasswordResetDialog(context,
              initialEmail: 'ana@b.fr', api: api),
          child: const Text('ouvrir'),
        ),
      ),
    ));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.showKeyboard(find.byType(TextField));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }
    expect(api.resetRequests, ['ana@b.fr']);
    api.hold!.complete();
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox());
    api.hold = Completer<void>();
    await tester.pumpWidget(
        MaterialApp(home: ResetPasswordPage(token: 'jeton', api: api)));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'nouveau-mdp');
    await tester.enterText(fields.at(1), 'nouveau-mdp');
    for (var i = 0; i < 2; i++) {
      await tester.showKeyboard(fields.at(1));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }
    expect(api.confirmations, hasLength(1));
    api.hold!.complete();
    await tester.pumpAndSettle();
  });
}
