import 'dart:async';

import 'package:eco_diet_v0/utils/text_labels.dart' show notSavedMessage;
import 'package:eco_diet_v0/widgets/account/folder_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> open(WidgetTester tester,
      {Future<String?> Function(FolderInput)? onSubmit,
      void Function(FolderInput?)? onClosed}) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              final input = await showFolderDialog(
                context,
                title: 'Nouveau dossier',
                confirmLabel: 'Créer',
                onSubmit: onSubmit,
              );
              onClosed?.call(input);
            },
            child: const Text('ouvrir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  Apéros ');
  }

  testWidgets('sans envoi : rend la saisie, nettoyée', (tester) async {
    FolderInput? input;
    await open(tester, onClosed: (i) => input = i);
    await tester.tap(find.bySemanticsLabel('Vert'));
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();
    expect(input?.label, 'Apéros');
    expect(input?.color.toARGB32(), Colors.green.toARGB32());
  });

  testWidgets('refus : message et saisie gardée, puis nouvel essai',
      (tester) async {
    final answers = ['Pas enregistré', null];
    await open(tester, onSubmit: (_) async => answers.removeAt(0));
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();
    expect(find.text('Pas enregistré'), findsOneWidget);
    expect(find.text('  Apéros '), findsOneWidget);
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();
    expect(find.text('Nouveau dossier'), findsNothing);
  });

  testWidgets('deux appuis d un coup : un seul envoi, la page reste',
      (tester) async {
    final answer = Completer<String?>();
    var sent = 0;
    await open(tester, onSubmit: (_) {
      sent++;
      return answer.future;
    });
    // Sans image entre les deux : le bouton n'a pas le temps de se griser.
    await tester.tap(find.text('Créer'));
    await tester.tap(find.text('Créer'));
    answer.complete(null);
    await tester.pumpAndSettle();
    expect(sent, 1);
    expect(find.text('Nouveau dossier'), findsNothing);
    expect(find.text('ouvrir'), findsOneWidget);
  });

  testWidgets('envoi trop long : on peut annuler, la page reste',
      (tester) async {
    final answer = Completer<String?>();
    await open(tester, onSubmit: (_) => answer.future);
    await tester.tap(find.text('Créer'));
    await tester.pump();
    await tester.tap(find.text('Annuler'));
    // La réponse arrive pendant que la fenêtre se referme.
    await tester.pump(const Duration(milliseconds: 20));
    answer.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Nouveau dossier'), findsNothing);
    expect(find.text('ouvrir'), findsOneWidget, reason: 'page gardée');
  });

  testWidgets('erreur imprévue : message, la fenêtre reste utilisable',
      (tester) async {
    await open(tester, onSubmit: (_) async => throw Exception('panne'));
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();
    expect(find.text(notSavedMessage), findsOneWidget);
    expect(find.text('  Apéros '), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('Nouveau dossier'), findsNothing);
  });
}
