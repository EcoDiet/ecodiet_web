import 'package:eco_diet_v0/models/recette.dart';
import 'package:eco_diet_v0/pages/publish_recipe_page.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/social_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Api implements EcoDietApi {
  @override
  Future<List<RecettePreview>> getAllRecettesPreview() async => [];

  @override
  SocialService? get social => null;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: PublishRecipePage(api: _Api())));
  await tester.pumpAndSettle();
}

Finder _field(String hint) => find.widgetWithText(TextField, hint);

void main() {
  test('joinFrench', () {
    expect(joinFrench([]), '');
    expect(joinFrench(['la photo']), 'la photo');
    expect(joinFrench(['a', 'b', 'c']), 'a, b et c');
  });

  testWidgets('ordinateur : aperçu et scores à gauche, ce qui manque en bas',
      (tester) async {
    await _pump(tester, const Size(1300, 1000));
    expect(find.text('Nouvelle recette'), findsOneWidget);
    expect(find.text('Titre de ta recette'), findsOneWidget);
    expect(find.text('Scores en direct'), findsOneWidget);
    expect(find.text('Il manque la photo, le titre et 5 autres éléments.'),
        findsOneWidget);

    await tester.enterText(
        _field('Ex. Curry de lentilles corail'), 'Curry de lentilles');
    await tester.enterText(_field('30'), '30');
    await tester.pump();
    expect(find.text('Curry de lentilles'), findsNWidgets(2)); // champ + aperçu
    expect(find.text('30 min  ·  4 portions'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('régimes affichés avec les libellés de l\'app', (tester) async {
    await _pump(tester, const Size(1300, 1000));
    expect(find.text('Végan'), findsOneWidget);
    expect(find.text('Vegan'), findsNothing);
  });

  testWidgets('type de plat et régime : un seul choix chacun', (tester) async {
    await _pump(tester, const Size(1300, 1000));
    await tester.tap(find.text('Végan'));
    await tester.tap(find.text('Végétarien'));
    await tester.tap(find.text('Plat principal'));
    await tester.pump();
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));

    await tester.tap(find.text('Plat principal'));
    await tester.pump();
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('portions : − / + et aperçu', (tester) async {
    await _pump(tester, const Size(1300, 1000));
    await tester.tap(find.byTooltip('Une portion de plus'));
    await tester.pump();
    expect(find.text('5 portions'), findsOneWidget);
    await tester.tap(find.byTooltip('Une portion de moins'));
    await tester.pump();
    await tester.tap(find.byTooltip('Une portion de moins'));
    await tester.pump();
    expect(find.text('3 portions'), findsOneWidget);
  });

  testWidgets('publier trop tôt : tout ce qui manque, en entier',
      (tester) async {
    await _pump(tester, const Size(1300, 1000));
    await tester.tap(find.text('Publier'));
    await tester.pump();
    expect(
      find.text('Il manque la photo, le titre, la durée, le type de plat, '
          'le régime, un ingrédient et une étape.'),
      findsOneWidget,
    );
  });

  testWidgets(
      'téléphone : une colonne, scores dans le formulaire, sans '
      'débordement', (tester) async {
    await _pump(tester, const Size(375, 812));
    await tester.scrollUntilVisible(find.text('Scores en direct'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Scores en direct'), findsOneWidget);
    expect(_field('Ingrédient (ex. tomate)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
