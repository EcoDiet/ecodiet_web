import 'dart:convert';
import 'dart:io';

import 'package:eco_diet_v0/models/recette.dart';
import 'package:eco_diet_v0/pages/home/home_models.dart';
import 'package:eco_diet_v0/pages/home/recipe_card.dart';
import 'package:eco_diet_v0/services/season_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Le vrai fichier embarqué : vérifie aussi qu'il reste lisible par l'app.
  final calendar = SeasonCalendar.fromJson(
    jsonDecode(File('assets/data/saison.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  const decembre = 12, juillet = 7;

  test('une ligne absente de la base est classée par les règles', () {
    // Formulation inédite : ni la quantité ni l'adjectif n'existent en base.
    expect(calendar.productsOf('7 Poireaux bien frais du marché'), ['poireau']);
    expect(calendar.productsOf('2 tomates cerises'), ['tomate']);
    expect(calendar.productsOf('1 boîte de petits pois'), isEmpty);
    expect(calendar.productsOf('1 cuillère d huile de maïs'), isEmpty);
    expect(calendar.productsOf('200 g de maïs'), ['mais']);
  });

  test('légumes d\'hiver : de saison en décembre, pas en juillet', () {
    const soupe = ['4 poireaux', '1 kg de carotte', '2 navets'];
    expect(calendar.evaluate(soupe, decembre)!.inSeason, isTrue);
    expect(calendar.evaluate(soupe, juillet)!.score, 0);
  });

  test('le score est la part des produits de saison', () {
    // Poireau de saison en décembre, tomate non.
    final season = calendar.evaluate(['1 poireau', '2 tomates'], decembre)!;
    expect(season.score, 0.5);
    expect(season.inSeason, isFalse);
  });

  test('un produit importé empêche le badge', () {
    final season = calendar.evaluate(['1 poireau', '2 avocats'], decembre)!;
    expect(season.score, 1);
    expect(season.hasImported, isTrue);
    expect(season.inSeason, isFalse);
  });

  test('sans produit frais significatif : pas de saison', () {
    expect(calendar.evaluate(['200 g de filet de poulet'], decembre), isNull);
    // Ingrédient importé seul : rien à évaluer.
    expect(calendar.evaluate(['avocat'], decembre), isNull);
  });

  testWidgets('la carte affiche « De saison » seulement si la recette l\'est',
      (tester) async {
    SeasonCalendar.instance = calendar;
    addTearDown(() => SeasonCalendar.instance = SeasonCalendar.empty());

    RecipeDisplayModel card(List<String> ingredients) =>
        RecipeDisplayModel.fromPreview(
          RecettePreview(
            recetteId: 'r1',
            titre: 'Pot-au-feu',
            photo: '',
            dureeMinute: 30,
            tempsBinId: 1,
            ingredients: ingredients,
          ),
          const {},
          now: DateTime(2026, decembre, 9),
        );

    Future<void> pump(RecipeDisplayModel recipe) => tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 220,
                  height: 220,
                  child: RecipeCard(recipe: recipe, onToggleFavorite: () {}),
                ),
              ),
            ),
          ),
        );

    await pump(card(['4 poireaux', '1 kg de carotte']));
    expect(find.text('De saison'), findsOneWidget);

    await pump(card(['2 tomates']));
    expect(find.text('De saison'), findsNothing);
  });
}
