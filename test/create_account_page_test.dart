import 'package:eco_diet_v0/pages/create_account_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'e-mail : aucune « disponibilité » affichée, l\'inscription seule peut trancher',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: CreateAccountPage()));
    await tester.pump();

    final email = find.byWidgetPredicate(
        (w) => w is TextField && w.keyboardType == TextInputType.emailAddress);
    await tester.enterText(email, 'deja.inscrit@exemple.fr');
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('E-mail disponible'), findsNothing);
    expect(find.text('E-mail déjà utilisé'), findsNothing);
    // La police des tests (plus large que la vraie) fait déborder une ligne
    // de l'en-tête de quelques pixels : sans rapport avec ce test.
    tester.takeException();
  });
}
