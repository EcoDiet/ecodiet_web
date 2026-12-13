import 'package:eco_diet_v0/models/recipe_display.dart';
import 'package:eco_diet_v0/pages/feed/feed_page.dart';
import 'package:eco_diet_v0/pages/folder/folder_widgets.dart';
import 'package:eco_diet_v0/widgets/recipe/recipe_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Ce que chaque carte envoie à la fiche recette (`/recipe`).

void main() {
  final recipe = RecipeDisplayModel(
    id: 'r1',
    title: 'Curry',
    category: 'plat principal',
    ingredients: const ['Lentilles'],
    durationMinutes: 30,
  );

  for (final (name, card) in <(String, Widget)>[
    ('carte de recette', RecipeCard(recipe: recipe)),
    ('recette du fil', FeedPost(recipe: recipe, onToggleFavorite: () {})),
    (
      'recette d un dossier, ordinateur',
      DesktopFolderCard(recipe: recipe, onRemove: () {})
    ),
    ('recette d un dossier, téléphone', MobileFolderCard(recipe: recipe)),
  ]) {
    testWidgets('$name : ouvre la fiche, avec le type de plat', (tester) async {
      Object? received;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(child: SizedBox(width: 320, height: 420, child: card)),
        ),
        routes: {
          '/recipe': (context) {
            received = ModalRoute.of(context)!.settings.arguments;
            return const Scaffold(body: Text('fiche'));
          },
        },
      ));
      await tester.tap(find.text('Curry'));
      await tester.pumpAndSettle();

      expect(find.text('fiche'), findsOneWidget);
      expect(received,
          {'id': 'r1', 'title': 'Curry', 'description': 'plat principal'});
      // La fiche s'ouvre par-dessus : on revient à la carte.
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(find.text('Curry'), findsOneWidget);
    });
  }
}
