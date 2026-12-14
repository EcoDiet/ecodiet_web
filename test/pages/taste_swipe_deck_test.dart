import 'package:eco_diet_v0/models/recipe_display.dart';
import 'package:eco_diet_v0/pages/taste/swipe_card.dart';
import 'package:eco_diet_v0/pages/taste/taste_summary.dart';
import 'package:eco_diet_v0/pages/taste/taste_swipe_deck.dart';
import 'package:eco_diet_v0/pages/taste/taste_swipe_page.dart';
import 'package:eco_diet_v0/rules/taste_logic.dart';
import 'package:eco_diet_v0/rules/taste_recommendation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../helpers/screen.dart';

RecipeDisplayModel _r(String id) => RecipeDisplayModel(
      id: id,
      title: 'Recette $id',
      category: 'plat principal',
      ingredients: const ['tomate', 'riz'],
      durationMinutes: 20,
    );

Future<List<SwipeVote>?> _pump(
  WidgetTester tester,
  List<RecipeDisplayModel> deck,
  void Function(List<SwipeVote>) onFinished,
) async {
  setScreenSize(tester, const Size(420, 860));
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: TasteSwipeDeck(deck: deck, onFinished: onFinished),
    ),
  ));
  await tester.pump();
  return null;
}

void main() {
  testWidgets('boutons, annulation et fin de pile', (tester) async {
    List<SwipeVote>? result;
    await _pump(tester, [_r('a'), _r('b'), _r('c')], (v) => result = v);

    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.text('Recette a'), findsOneWidget);

    await tester.tap(find.byTooltip('Ça me tente'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);

    await tester.tap(find.byTooltip('Pas pour moi'));
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);

    // Annuler revient sur la carte b.
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);

    await tester.tap(find.byTooltip('Coup de cœur, ajouter aux favoris'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Pas pour moi'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.map((v) => '${v.recipeId}:${v.verdict.name}'), [
      'a:like',
      'b:superLike',
      'c:dislike',
    ]);
  });

  testWidgets('glisser à droite ou à gauche vote ; un petit geste revient',
      (tester) async {
    List<SwipeVote>? result;
    await _pump(tester, [_r('a'), _r('b')], (v) => result = v);

    // Petit déplacement : la carte revient, aucun vote.
    await tester.drag(find.byType(SwipeRecipeCard).last, const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(find.text('1 / 2'), findsOneWidget);

    await tester.drag(find.byType(SwipeRecipeCard).last, const Offset(250, 0));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);

    await tester.drag(find.byType(SwipeRecipeCard).last, const Offset(-250, 0));
    await tester.pumpAndSettle();

    expect(result!.map((v) => v.verdict),
        [SwipeVerdict.like, SwipeVerdict.dislike]);
  });

  testWidgets('fiche détaillée : ouverture, contenu, fermeture et vote',
      (tester) async {
    setScreenSize(tester, const Size(420, 860));
    final recipe = RecipeDisplayModel(
      id: 'dhal',
      title: 'Dhal de lentilles',
      category: 'plat principal',
      ingredients: const [
        '"200 g de lentilles corail"',
        '1 boîte de lait de coco',
        '1 cuillère à café de curry',
      ],
      utensils: const ['1 casserole', '1 planche'],
      occasions: const ['quotidien'],
      diets: 'vegan',
      durationMinutes: 30,
    );
    final loaded = <String>[];
    List<SwipeVote>? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TasteSwipeDeck(
          deck: [recipe, _r('b')],
          onFinished: (v) => result = v,
          loadSteps: (id) async {
            loaded.add(id);
            return [
              'Rincer les lentilles.',
              'Cuire 20 min dans le lait de coco.'
            ];
          },
        ),
      ),
    ));
    await tester.pump();

    await tester.tap(find.text('Voir la recette'));
    await tester.pumpAndSettle();

    expect(loaded, ['dhal']);
    expect(find.text('200 g de lentilles corail'), findsOneWidget);
    expect(find.text('1 boîte de lait de coco'), findsOneWidget);
    expect(find.text('Quotidien'), findsOneWidget);
    // Le bas de la fiche n'est construit qu'une fois déroulé.
    final sheet = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(find.text('Rincer les lentilles.'), 120,
        scrollable: sheet);
    await tester.scrollUntilVisible(
        find.text('Aucun allergène majeur signalé.'), 120,
        scrollable: sheet);
    expect(find.text('Casserole'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Échap revient à la carte.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Rincer les lentilles.'), findsNothing);
    expect(find.text('Voir la recette'), findsOneWidget);

    // Toucher la carte rouvre la fiche ; on vote depuis la fiche.
    await tester.tap(find.text('Dhal de lentilles'));
    await tester.pumpAndSettle();
    expect(find.text('Réduire'), findsOneWidget);
    await tester.tap(find.byTooltip('Ça me tente'));
    await tester.pumpAndSettle();
    expect(find.text('Réduire'), findsNothing);
    expect(find.text('2 / 2'), findsOneWidget);

    await tester.tap(find.byTooltip('Pas pour moi'));
    await tester.pumpAndSettle();
    expect(result!.map((v) => '${v.recipeId}:${v.verdict.name}'),
        ['dhal:like', 'b:dislike']);
  });

  testWidgets('fiche détaillée sans étapes : message clair', (tester) async {
    setScreenSize(tester, const Size(420, 860));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TasteSwipeDeck(
          deck: [_r('a')],
          onFinished: (_) {},
          loadSteps: (_) async => throw Exception('hors ligne'),
        ),
      ),
    ));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Les étapes ne sont pas disponibles pour cette recette.'),
        findsOneWidget);
  });

  testWidgets('petit écran (360 × 640) : pas de débordement', (tester) async {
    setScreenSize(tester, const Size(360, 640));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: TasteSwipeDeck(deck: [_r('a'), _r('b')], onFinished: (_) {}),
        ),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Recette a'), findsOneWidget);
  });

  for (final (device, size) in [
    ('petit téléphone', const Size(320, 640)),
    ('tablette', const Size(800, 900)),
  ]) {
    testWidgets('textes longs et agrandis, $device : rien ne déborde',
        (tester) async {
      setScreenSize(tester, size);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final recipe = RecipeDisplayModel(
        id: 'a',
        title: 'Gratin de chou-fleur rôti aux épices douces et noisettes',
        category: 'plat principal',
        ingredients: const ['200 g de chou-fleur violet de Sicile émincé'],
        allergens: const ['fruits à coque'],
        occasions: const ['repas de fête'],
        durationMinutes: 95,
      );
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: TasteSwipeDeck(
              deck: [recipe, _r('b')],
              onFinished: (_) {},
              loadSteps: (_) async => ['Cuire longtemps. ' * 10],
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Voir la recette'));
      await tester.pumpAndSettle();
      expect(find.text('Réduire'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  // Inscription sur un petit téléphone : il ne reste presque rien à la photo.
  for (final (place, height, onPhoto) in [
    ('carte haute : sur la photo', 480.0, true),
    ('carte basse : à côté du titre', 210.0, false),
  ]) {
    testWidgets('« Voir la recette », $place', (tester) async {
      setScreenSize(tester, const Size(375, 600));
      var opened = 0;
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
        home: Scaffold(
          body: SizedBox(
            width: 335,
            height: height,
            child:
                SwipeRecipeCard(recipe: _r('a'), onShowDetails: () => opened++),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final button = onPhoto
          ? find.text('Voir la recette')
          : find.byTooltip('Voir la recette');
      expect(button, findsOneWidget);
      final card = tester.getRect(find.byType(SwipeRecipeCard));
      expect(card.contains(tester.getRect(button).topLeft), isTrue);
      expect(card.contains(tester.getRect(button).bottomRight), isTrue);
      await tester.tap(button);
      expect(opened, 1);
    });
  }

  testWidgets('bilan : goûts, ingrédients préférés et actions, texte doublé',
      (tester) async {
    setScreenSize(tester, const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final recipes = [_r('a'), _r('b')];
    final votes = [for (final r in recipes) SwipeVote(r.id, SwipeVerdict.like)];
    final actions = <String>[];
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
      home: Scaffold(
        body: SingleChildScrollView(
          child: TasteSummary(
            profile: buildTasteProfile(recipes, votes),
            ingredients: topIngredients(ingredientPreferences(
                votes, {for (final r in recipes) r.id: r})),
            note: superLikeNote(2, pending: false),
            primaryLabel: 'Voir mes recommandations',
            onPrimary: () => actions.add('voir'),
            onRestart: () => actions.add('recommencer'),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('100 %'), findsWidgets);
    expect(find.text('2 recettes coup de cœur ajoutées à tes favoris.'),
        findsOneWidget);
    for (final label in ['Voir mes recommandations', 'Recommencer']) {
      await tester.ensureVisible(find.text(label));
      await tapAndSettle(tester, find.text(label));
    }
    expect(actions, ['voir', 'recommencer']);
  });

  testWidgets('« Mes goûts » : titre à gauche, même sur iPhone',
      (tester) async {
    setScreenSize(tester, const Size(375, 700));
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(platform: TargetPlatform.iOS),
      home: const TasteSwipePage(),
    ));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Mes goûts')).dx, lessThan(100));
  });

  testWidgets('les flèches du clavier votent', (tester) async {
    List<SwipeVote>? result;
    await _pump(tester, [_r('a'), _r('b')], (v) => result = v);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();

    expect(result!.map((v) => v.verdict),
        [SwipeVerdict.superLike, SwipeVerdict.like]);
  });
}
