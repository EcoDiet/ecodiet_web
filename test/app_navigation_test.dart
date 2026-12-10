import 'package:eco_diet_v0/widgets/app_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Écran principal factice (`/home`) qui affiche l'onglet courant, et une
/// page ouverte par-dessus avec la barre compacte.
Widget _app() => MaterialApp(
      initialRoute: '/home',
      routes: {
        '/home': (_) => ValueListenableBuilder<int>(
              valueListenable: currentTab,
              builder: (_, tab, __) => Scaffold(body: Text('onglet $tab')),
            ),
        '/recipe': (_) => const WithAppNavigation(
              child: Scaffold(body: Text('recette')),
            ),
      },
    );

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUp(() => currentTab.value = 0);

  testWidgets('ordinateur : barre compacte sur une page ouverte par-dessus',
      (tester) async {
    _setSize(tester, const Size(1280, 800));
    await tester.pumpWidget(_app());
    Navigator.of(tester.element(find.text('onglet 0'))).pushNamed('/recipe');
    await tester.pumpAndSettle();

    expect(find.text('recette'), findsOneWidget);
    for (final label in ['Accueil', 'Fil', 'Favoris', 'Profil', 'Quitter']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('téléphone : pas de barre, la page reste seule', (tester) async {
    _setSize(tester, const Size(375, 812));
    await tester.pumpWidget(_app());
    Navigator.of(tester.element(find.text('onglet 0'))).pushNamed('/recipe');
    await tester.pumpAndSettle();

    expect(find.text('recette'), findsOneWidget);
    expect(find.byType(CompactNavRail), findsNothing);
  });

  testWidgets("un onglet de la barre ferme les pages et l'affiche",
      (tester) async {
    _setSize(tester, const Size(1280, 800));
    await tester.pumpWidget(_app());
    final navigator = Navigator.of(tester.element(find.text('onglet 0')));
    navigator.pushNamed('/recipe');
    await tester.pumpAndSettle();
    navigator.pushNamed('/recipe');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fil').last);
    await tester.pumpAndSettle();

    expect(find.text('recette'), findsNothing);
    expect(find.text('onglet 1'), findsOneWidget);
    expect(currentTab.value, 1);
  });
}
