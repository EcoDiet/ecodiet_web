import 'package:eco_diet_v0/pages/home/filter_choices.dart';
import 'package:eco_diet_v0/pages/home/filter_panel.dart';
import 'package:eco_diet_v0/models/recipe_filters.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _allergens = [
  'Arachide', 'Céleri', 'Crustacés', 'Fruits à coque', 'Gluten', 'Lactose',
  'Lupin', 'Mollusques', 'Moutarde', 'Œuf', 'Poisson', 'Sésame', 'Soja',
  'Sulfites', //
];

Future<List<RecipeFilters>> _pump(WidgetTester tester,
    {RecipeFilters? initial}) async {
  tester.view.physicalSize = const Size(430, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final applied = <RecipeFilters>[];
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: FilterPanel(
        initialFilters: initial ?? RecipeFilters.empty(),
        ingredientOptions: const ['Agneau', 'Ail', 'Lentilles', 'Lait de coco'],
        utensilOptions: const ['Four', 'Poêle'],
        dietOptions: const ['Dessert', 'Plat principal', 'Vegan', 'Végétarien'],
        allergenOptions: _allergens,
        // Faux compte : 42 sans filtre, 3 dès qu'un filtre est choisi.
        countFor: (f) => f.activeCount == 0 ? 42 : 3,
        onApply: applied.add,
        onClose: () {},
      ),
    ),
  ));
  return applied;
}

void main() {
  test('libellé du bouton', () {
    expect(showRecipesLabel(0), 'Aucune recette');
    expect(showRecipesLabel(1), 'Voir 1 recette');
    expect(showRecipesLabel(42), 'Voir 42 recettes');
  });

  testWidgets('plus de pastilles de suggestion sous la recherche',
      (tester) async {
    await _pump(tester);
    expect(find.text('Ajouter un ingrédient…'), findsOneWidget);
    expect(find.text('Agneau'), findsNothing);
    expect(find.text('Ail'), findsNothing);
    // Ustensiles repliés par défaut.
    expect(find.text('Four, poêle, casserole…'), findsNothing);
  });

  testWidgets('types de plat et régimes séparés ; le bouton annonce le compte',
      (tester) async {
    final applied = await _pump(tester);
    expect(find.text('Type de plat'), findsOneWidget);
    expect(find.text('Régime'), findsOneWidget);
    expect(find.text('Voir 42 recettes'), findsOneWidget);

    await tester.tap(find.text('Végétarien'));
    await tester.pump();
    expect(find.text('Voir 3 recettes'), findsOneWidget);
    expect(find.text('1'), findsOneWidget); // pastille du titre

    await tester.tap(find.text('Voir 3 recettes'));
    expect(applied.single.diets, {'Végétarien'});
  });

  testWidgets('ingrédient choisi dans la liste, puis retiré', (tester) async {
    await _pump(tester);
    await tester.enterText(
        find.widgetWithText(TextField, 'Ajouter un ingrédient…'), 'lent');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lentilles'));
    await tester.pumpAndSettle();
    // Liste refermée, champ vidé : le choix est visible en pastille.
    expect(find.text('Agneau'), findsNothing);
    expect(
        tester.widget<TextField>(find.byType(TextField).first).controller?.text,
        isEmpty);

    expect(find.bySemanticsLabel('Retirer Lentilles'), findsOneWidget);
    expect(find.text('Voir 3 recettes'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Retirer Lentilles'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Retirer Lentilles'), findsNothing);
    expect(find.text('Voir 42 recettes'), findsOneWidget);
  });

  testWidgets('allergènes repliés derrière « + N »', (tester) async {
    await _pump(tester);
    expect(find.text('Arachide'), findsOneWidget);
    expect(find.text('Sulfites'), findsNothing);
    await tester.tap(find.text('+ 5'));
    await tester.pump();
    expect(find.text('Sulfites'), findsOneWidget);
  });

  testWidgets('un allergène déjà exclu reste visible même replié',
      (tester) async {
    await _pump(tester,
        initial: RecipeFilters.empty()..allergens.add('Sulfites'));
    expect(find.text('Sulfites'), findsOneWidget);
    expect(find.text('+ 4'), findsOneWidget);
  });

  testWidgets('barres de choix, interrupteurs et « Tout effacer »',
      (tester) async {
    final applied = await _pump(tester);
    await tester.tap(find.text('< 30 min'));
    await tester.tap(find.text('A ou B').first); // impact carbone
    await tester.tap(find.text('De saison uniquement'));
    await tester.pump();
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.text('Voir 3 recettes'));
    final f = applied.last;
    expect(f.maxTimeMinutes, 29);
    expect(f.maxCarbonGrade?.index, 1);
    expect(f.inSeasonOnly, isTrue);

    await tester.tap(find.text('Tout effacer'));
    await tester.pump();
    expect(find.text('Voir 42 recettes'), findsOneWidget);
  });

  testWidgets('sans objectif, l\'interrupteur est grisé avec une aide',
      (tester) async {
    await _pump(tester);
    expect(find.text('Choisis ton objectif dans ton profil.'), findsOneWidget);
    final adapted = find.ancestor(
        of: find.text('Adaptées à mon objectif'),
        matching: find.byType(SwitchRow));
    final sw = tester.widget<Switch>(
        find.descendant(of: adapted, matching: find.byType(Switch)));
    expect(sw.onChanged, isNull);
  });

  testWidgets('ustensiles dépliés si déjà choisis', (tester) async {
    await _pump(tester, initial: RecipeFilters.empty()..utensils.add('Four'));
    expect(find.text('Four, poêle, casserole…'), findsOneWidget);
    expect(find.bySemanticsLabel('Retirer Four'), findsOneWidget);
  });
}
