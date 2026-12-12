import 'package:eco_diet_v0/pages/home/recipe_card.dart';
import 'package:eco_diet_v0/pages/user_profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_account.dart';

void main() {
  testWidgets('recettes d un membre : photos à la même hauteur, notées ou non',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final account = FakeAccount()
      ..publicProfile = {'user_id': fakeAccountId, 'pseudo': 'camille'}
      ..recipes = [
        {
          ...fakeRecipeRow('r1', 'Gratin de chou'),
          'note_moyenne': 4.5,
          'nb_notes': 2,
        },
        fakeRecipeRow('r2', 'Soupe de lentilles'),
      ];
    await account.signIn(tester);
    await tester.pumpWidget(
        const MaterialApp(home: UserProfilePage(userId: fakeAccountId)));
    await tester.pumpAndSettle();

    double photoHeight(String title) => tester
        .getSize(find
            .descendant(
                of: find.ancestor(
                    of: find.text(title), matching: find.byType(RecipeCard)),
                matching: find.byType(Stack))
            .first)
        .height;
    expect(find.textContaining('4,5 (2)'), findsOneWidget);
    expect(photoHeight('Soupe de lentilles'), photoHeight('Gratin de chou'));
  });
}
