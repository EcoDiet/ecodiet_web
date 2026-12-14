import 'package:eco_diet_v0/widgets/account/password_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Connexion et inscription. « Afficher » puis taper s'essaie aussi à la main
// dans un navigateur : voir login_page_test.

void main() {
  testWidgets('masqué ou affiché, avec le bouton qui l explique',
      (tester) async {
    final controller = TextEditingController(text: 'secret');
    addTearDown(controller.dispose);
    var obscure = true;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => PasswordField(
            controller: controller,
            label: 'Mot de passe',
            hint: 'Ton mot de passe',
            obscure: obscure,
            onToggle: () => setState(() => obscure = !obscure),
          ),
        ),
      ),
    ));
    TextField field() => tester.widget(find.byType(TextField));
    expect(field().obscureText, isTrue);
    expect(field().autofillHints, isNull);
    expect(find.byTooltip('Afficher le mot de passe'), findsOneWidget);

    await tester.tap(find.text('Afficher'));
    await tester.pump();
    expect(field().obscureText, isFalse);
    expect(find.byTooltip('Masquer le mot de passe'), findsOneWidget);
    expect(controller.text, 'secret');
  });
}
