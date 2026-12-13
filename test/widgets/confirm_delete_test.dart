import 'package:eco_diet_v0/models/user.dart';
import 'package:eco_diet_v0/pages/recipe_infos/review_dialogs.dart';
import 'package:eco_diet_v0/services/review_service.dart';
import 'package:eco_diet_v0/utils/app_colors.dart';
import 'package:eco_diet_v0/widgets/account/folder_dialogs.dart';
import 'package:eco_diet_v0/widgets/confirm_delete.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// La demande avant de supprimer, au caractère près : l'espace avant « ? » est
// insécable. Celle d'une recette est dans `profile_page_test.dart`.

void main() {
  final comment = RecipeComment(
    id: 1,
    recipeId: 'r1',
    authorId: 'lea',
    authorPseudo: 'lea',
    text: 'Très bon.',
    createdAt: DateTime(2026, 11, 3),
  );
  final folder = UserFolder(
      folderId: 1, userId: 'u', label: 'Apéros', color: Colors.orange);

  for (final (name, ask, title, message) in [
    (
      'quoi que ce soit',
      (BuildContext c) => confirmDelete(c,
          title: 'Supprimer ceci ?', message: 'Pour toujours.'),
      'Supprimer ceci ?',
      'Pour toujours.',
    ),
    (
      'son commentaire',
      (BuildContext c) => confirmDeleteComment(c, comment, mine: true),
      'Supprimer le commentaire ?',
      'Ton commentaire sera supprimé définitivement.',
    ),
    (
      'le commentaire d un autre',
      (BuildContext c) => confirmDeleteComment(c, comment, mine: false),
      'Supprimer le commentaire ?',
      'Le commentaire de @lea sera supprimé définitivement de ta recette.',
    ),
    (
      'un dossier',
      (BuildContext c) => confirmDeleteFolder(c, folder),
      'Supprimer le dossier ?',
      'Veux-tu supprimer le dossier "Apéros" ? Cette action est irréversible.',
    ),
  ]) {
    group('supprimer $name', () {
      /// Ouvre la demande, touche ce que [answer] désigne, rend la réponse.
      Future<bool?> open(
          WidgetTester tester, Future<void> Function() answer) async {
        bool? confirmed;
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => confirmed = await ask(context),
                child: const Text('ouvrir'),
              ),
            ),
          ),
        ));
        await tester.tap(find.text('ouvrir'));
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
        expect(find.text(message), findsOneWidget);
        // « Annuler », puis « Supprimer » en rouge.
        expect(tester.getCenter(find.text('Annuler')).dx,
            lessThan(tester.getCenter(find.text('Supprimer')).dx));
        final delete = tester.widget<FilledButton>(find.ancestor(
            of: find.text('Supprimer'),
            matching: find.bySubtype<FilledButton>()));
        expect(delete.style!.backgroundColor!.resolve({}), AppColors.error);
        await answer();
        await tester.pumpAndSettle();
        expect(find.text(title), findsNothing);
        return confirmed;
      }

      testWidgets('« Supprimer » confirme', (tester) async {
        expect(await open(tester, () => tester.tap(find.text('Supprimer'))),
            isTrue);
      });

      testWidgets('« Annuler » et un appui à côté renoncent', (tester) async {
        expect(await open(tester, () => tester.tap(find.text('Annuler'))),
            isFalse);
        expect(await open(tester, () => tester.tapAt(const Offset(5, 5))),
            isFalse);
      });
    });
  }
}
