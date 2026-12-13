import 'package:eco_diet_v0/widgets/account/open_user_profile.dart';
import 'package:eco_diet_v0/widgets/account/profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Ce que reçoit la page d'un membre (`/user`). Les autres liens vers elle sont
// dans les tests du profil, du fil, des avis et des listes d'abonnés.

void main() {
  for (final (name, link) in <(String, Widget)>[
    (
      'openUserProfile',
      Builder(
        builder: (context) => TextButton(
          onPressed: () => openUserProfile(context, 'lea'),
          child: const Text('par @lea'),
        ),
      )
    ),
    ('auteur d une recette', const AuthorLink(userId: 'lea', pseudo: 'lea')),
  ]) {
    testWidgets('$name : ouvre le profil par-dessus la page', (tester) async {
      Object? received;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Center(child: link)),
        routes: {
          '/user': (context) {
            received = ModalRoute.of(context)!.settings.arguments;
            return const Scaffold(body: Text('profil'));
          },
        },
      ));
      await tester.tap(find.textContaining('@lea', findRichText: true));
      await tester.pumpAndSettle();
      expect(find.text('profil'), findsOneWidget);
      expect(received, {'id': 'lea'});

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(find.textContaining('@lea', findRichText: true), findsOneWidget);
    });
  }
}
