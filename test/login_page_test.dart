import 'package:eco_diet_v0/pages/login_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // E-mail vide : la tentative de connexion se voit à ce message, sans réseau.
  const attempted = 'Remplis tous les champs';

  Future<(Finder, Finder)> open(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginPage()));
    return (
      find.widgetWithText(TextFormField, 'E-mail'),
      find.widgetWithText(TextFormField, 'Mot de passe'),
    );
  }

  testWidgets('Entrée dans le mot de passe lance la connexion', (tester) async {
    final (_, password) = await open(tester);
    await tester.enterText(password, 'secret');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text(attempted), findsOneWidget);
  });

  testWidgets('Entrée dans l’e-mail lance la connexion si le mot de passe est rempli',
      (tester) async {
    final (email, password) = await open(tester);
    await tester.enterText(password, 'secret');
    await tester.showKeyboard(email);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(find.text(attempted), findsOneWidget);
  });

  testWidgets('Entrée dans l’e-mail passe au mot de passe s’il est vide',
      (tester) async {
    final (email, password) = await open(tester);
    await tester.enterText(email, 'a@b.fr');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(find.text(attempted), findsNothing);
    final field = tester.widget<EditableText>(
        find.descendant(of: password, matching: find.byType(EditableText)));
    expect(field.focusNode.hasFocus, isTrue);
  });
}
