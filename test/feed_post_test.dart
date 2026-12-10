import 'package:eco_diet_v0/pages/feed_page.dart';
import 'package:eco_diet_v0/pages/home/home_models.dart';
import 'package:eco_diet_v0/services/carbon_calculator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets("une recette du fil : auteur, date, note et détails",
      (tester) async {
    var favoriteTaps = 0;
    final recipe = RecipeDisplayModel(
      id: 'r1',
      title: 'Dahl de lentilles corail',
      category: 'plat principal',
      ingredients: 'Lentilles corail, Lait de coco',
      utensils: '',
      allergens: '',
      duration: '35 min',
      carbon: const RecipeCarbon(intensity: 0.9, coverage: 1),
      rating: 4.5,
      ratingCount: 2,
      authorId: 'u1',
      authorPseudo: 'lea',
      createdAt: DateTime.now().subtract(const Duration(hours: 3)),
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(
            width: 400,
            child: FeedPost(
              recipe: recipe,
              onToggleFavorite: () => favoriteTaps++,
            ),
          ),
        ),
      ),
    ));

    expect(find.text('@lea'), findsOneWidget);
    expect(find.text('il y a 3 h'), findsOneWidget);
    expect(find.text('Dahl de lentilles corail'), findsOneWidget);
    expect(find.text('★ 4,5 (2) · Plat principal · 35 min'), findsOneWidget);

    await tester.tap(find.byTooltip('Ajouter aux favoris'));
    expect(favoriteTaps, 1);
  });
}
