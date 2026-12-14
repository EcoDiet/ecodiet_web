import 'package:eco_diet_v0/widgets/recipe/duration_badge.dart';
import 'package:eco_diet_v0/widgets/recipe/recipe_lists.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../helpers/screen.dart';

// Pièces partagées par la fiche recette et les cartes des goûts.

Future<void> _pump(WidgetTester tester, Widget child,
    {double width = 400, double textScale = 1}) async {
  setScreenSize(tester, Size(width, 800));
  await tester.pumpWidget(MaterialApp(
    theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
    builder: (context, page) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: page!,
    ),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ));
  await tester.pumpAndSettle();
}

const _facts = RecipeFacts([
  (Icons.access_time_rounded, 'Temps', '45 min'),
  (Icons.signal_cellular_alt_rounded, 'Difficulté', 'Difficile'),
  (Icons.shopping_basket_outlined, 'Ingrédients', '3'),
]);

void main() {
  testWidgets('RecipeFacts : chaque valeur est lue avec son libellé',
      (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _facts);
    for (final label in [
      '45 min\nTemps',
      'Difficile\nDifficulté',
      '3\nIngrédients'
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
    handle.dispose();
  });

  testWidgets('RecipeFacts : un libellé reste sur une ligne, texte agrandi',
      (tester) async {
    await _pump(tester, _facts, width: 260, textScale: 1.5);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.text('Ingrédients')).height,
        tester.getSize(find.text('Temps')).height);
  });

  testWidgets('RecipeItemList : nombre, puces ou numéros', (tester) async {
    await _pump(tester, const RecipeItemList('Ingrédients', ['Riz', 'Sel']));
    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsNothing);
    await _pump(tester,
        const RecipeItemList('Étapes', ['Cuire', 'Saler'], numbered: true));
    expect(find.text('1'), findsOneWidget);
    expect(find.text('Saler'), findsOneWidget);
  });

  testWidgets('DurationBadge : la durée', (tester) async {
    await _pump(tester, const Row(children: [DurationBadge('1h 15min')]));
    expect(find.text('1h 15min'), findsOneWidget);
  });
}
