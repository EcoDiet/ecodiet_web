import 'package:eco_diet_v0/models/recipe_display.dart';
import 'package:eco_diet_v0/models/quiz.dart';
import 'package:eco_diet_v0/pages/home/quiz_card.dart';
import 'package:eco_diet_v0/widgets/recipe/recipe_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) =>
    MaterialApp(home: Scaffold(body: Center(child: child)));

void main() {
  final quiz =
      QuizPreview(id: '1', title: 'Les légumes', description: 'Saison');

  testWidgets('QuizCard : titre et « Jouer », même étroite', (tester) async {
    for (final width in [280.0, 360.0]) {
      await tester.pumpWidget(
          _wrap(SizedBox(width: width, child: QuizCard(quiz: quiz))));
      expect(find.text('Les légumes'), findsOneWidget);
      expect(find.text('Jouer'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('RecipeCard épurée : titre et durée, ni cœur ni ingrédients',
      (tester) async {
    final recipe = RecipeDisplayModel(
      id: 'r1',
      title: 'Curry',
      category: 'plat principal',
      ingredients: const ['Lentilles', 'Lait de coco'],
      durationMinutes: 30,
    );
    await tester.pumpWidget(_wrap(SizedBox(
      width: 220,
      height: 220,
      child: RecipeCard(recipe: recipe),
    )));
    expect(find.text('Curry'), findsOneWidget);
    expect(find.text('30 min'), findsOneWidget);
    expect(find.byTooltip('Ajouter aux favoris'), findsNothing);
    expect(find.textContaining('Lentilles'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets("carte : « par @pseudo » d'un membre comme du compte officiel",
      (tester) async {
    RecipeDisplayModel recipe({required bool official}) => RecipeDisplayModel(
          id: 'r1',
          title: 'Curry',
          category: 'plat principal',
          ingredients: const ['lentilles'],
          durationMinutes: 30,
          authorId: 'u1',
          authorPseudo: official ? 'Ecodiet' : 'lea',
          authorOfficial: official,
          rating: 4.5,
          ratingCount: 12,
        );
    for (final official in [false, true]) {
      await tester.pumpWidget(_wrap(SizedBox(
        width: 260,
        height: 220,
        child: RecipeCard(recipe: recipe(official: official)),
      )));
      expect(find.text(official ? '@Ecodiet' : '@lea'), findsOneWidget);
      expect(find.text('4,5 (12)'), findsOneWidget);
      // La coche verte seulement pour le compte officiel.
      expect(find.byIcon(Icons.verified),
          official ? findsOneWidget : findsNothing);
      // Photo, auteur et note tiennent dans la carte.
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('carte, lecteur d écran : nombre de membres qui ont noté',
      (tester) async {
    for (final (count, text) in [(1, '1 membre'), (2, '2 membres')]) {
      await tester.pumpWidget(_wrap(SizedBox(
        width: 260,
        height: 220,
        child: RecipeCard(
          recipe: RecipeDisplayModel(
            id: 'r1',
            title: 'Curry',
            category: 'plat principal',
            ingredients: const ['lentilles'],
            durationMinutes: 30,
            rating: 4.5,
            ratingCount: count,
          ),
        ),
      )));
      expect(
          find.bySemanticsLabel(
              'Recette : Curry, Plat principal, 30 min, notée 4,5 sur 5 par $text'),
          findsOneWidget);
    }
  });

  testWidgets(
      'titre sur deux lignes réservées : photos alignées, rien ne déborde',
      (tester) async {
    RecipeDisplayModel recipe(String title) => RecipeDisplayModel(
          id: title,
          title: title,
          category: 'plat principal',
          ingredients: const ['porc'],
          durationMinutes: 40,
          authorId: 'u1',
          authorPseudo: 'Ecodiet',
          authorOfficial: true,
          rating: 4.5,
          ratingCount: 12,
        );
    Future<double> photoHeight(String title) async {
      await tester.pumpWidget(_wrap(SizedBox(
        width: 200,
        height: 220,
        child: RecipeCard(recipe: recipe(title)),
      )));
      expect(tester.takeException(), isNull);
      return tester.getSize(find.byType(Stack).first).height;
    }

    final short = await photoHeight('Curry');
    final long = await photoHeight(
        "Sauté de porc au curry et à l'ananas, riz basmati et coriandre fraîche");
    // Même photo pour un titre court ou long : les cartes restent alignées.
    expect(short, long);
    expect(find.textContaining('riz basmati'), findsOneWidget);
  });

  testWidgets("carte sur le profil de l'auteur : pseudo pas répété",
      (tester) async {
    final recipe = RecipeDisplayModel(
      id: 'r1',
      title: 'Curry',
      category: 'plat principal',
      ingredients: const ['lentilles'],
      durationMinutes: 30,
      authorId: 'u1',
      authorPseudo: 'lea',
    );
    await tester.pumpWidget(_wrap(SizedBox(
      width: 220,
      height: 220,
      child: RecipeCard(recipe: recipe, showAuthor: false),
    )));
    expect(find.textContaining('@lea'), findsNothing);
    expect(find.text('Curry'), findsOneWidget);
  });
}
