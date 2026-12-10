import 'package:eco_diet_v0/widgets/app_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Écran principal factice (`/home`) qui affiche l'onglet courant, une page
/// ouverte par-dessus et la page de connexion, dans le cadre de l'app.
Widget _app() => MaterialApp(
      navigatorKey: appNavigatorKey,
      navigatorObservers: [appPageTracker],
      builder: (context, child) => AppFrame(child: child!),
      initialRoute: '/home',
      routes: {
        '/home': (_) => ValueListenableBuilder<int>(
              valueListenable: currentTab,
              builder: (_, tab, __) => Scaffold(body: Text('onglet $tab')),
            ),
        '/recipe': (_) => const Scaffold(body: Text('recette')),
        '/login': (_) => const Scaffold(body: Text('connexion')),
      },
    );

Future<void> _start(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app());
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    currentTab.value = 0;
    appPageTracker.reset();
  });

  testWidgets("ordinateur : une seule barre, qui reste pendant qu'on change "
      'de page', (tester) async {
    await _start(tester, const Size(1280, 800));
    expect(find.byType(AppSidebar), findsOneWidget);

    appNavigatorKey.currentState!.pushNamed('/recipe');
    // En pleine transition : toujours la même barre, pas une deuxième qui
    // arrive avec la page.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AppSidebar), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('recette'), findsOneWidget);
    expect(find.byType(AppSidebar), findsOneWidget);
  });

  testWidgets('les pages sont découpées à côté de la barre (animation)',
      (tester) async {
    await _start(tester, const Size(1280, 800));
    // Le navigateur est dans un ClipRect qui ne contient pas la barre : une
    // page qui glisse pendant l'animation ne peut pas la recouvrir.
    final clip = find.ancestor(
        of: find.byType(Navigator), matching: find.byType(ClipRect));
    expect(clip, findsWidgets);
    expect(
        find.descendant(of: clip.first, matching: find.byType(AppSidebar)),
        findsNothing);
    // Et la page commence bien à droite de la barre.
    expect(tester.getTopLeft(clip.first).dx,
        greaterThanOrEqualTo(AppSidebar.wideWidth));
  });

  testWidgets('grand écran : noms à côté des icônes ; plus étroit : repliée',
      (tester) async {
    await _start(tester, const Size(1280, 800));
    expect(find.text('Déconnexion'), findsOneWidget);
    expect(find.text('Mangez naturellement'), findsOneWidget);

    tester.view.physicalSize = const Size(900, 800);
    await tester.pumpAndSettle();
    expect(find.text('Quitter'), findsOneWidget);
    expect(find.text('Mangez naturellement'), findsNothing);
    for (final label in ['Accueil', 'Fil', 'Favoris', 'Profil']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets(
      "téléphone : une seule barre en bas, qui reste pendant qu'on change "
      'de page', (tester) async {
    await _start(tester, const Size(375, 812));
    expect(find.byType(AppSidebar), findsNothing);
    expect(find.byType(AppBottomBar), findsOneWidget);

    appNavigatorKey.currentState!.pushNamed('/recipe');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(AppBottomBar), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('recette'), findsOneWidget);
    expect(find.byType(AppBottomBar), findsOneWidget);
    // La page s'arrête au-dessus de la barre : la barre ne la cache pas.
    expect(tester.getBottomLeft(find.byType(Scaffold).last).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(AppBottomBar)).dy));
  });

  testWidgets('téléphone : un onglet de la barre du bas ferme les pages',
      (tester) async {
    await _start(tester, const Size(375, 812));
    appNavigatorKey.currentState!.pushNamed('/recipe');
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.dynamic_feed_outlined));
    await tester.pumpAndSettle();

    expect(find.text('recette'), findsNothing);
    expect(find.text('onglet 1'), findsOneWidget);
  });

  testWidgets('téléphone : barre masquée quand le clavier est ouvert',
      (tester) async {
    await _start(tester, const Size(375, 812));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(find.byType(AppBottomBar), findsNothing);
  });

  testWidgets('connexion : pas de barre', (tester) async {
    await _start(tester, const Size(1280, 800));
    appNavigatorKey.currentState!
        .pushNamedAndRemoveUntil('/login', (_) => false);
    await tester.pumpAndSettle();
    expect(find.text('connexion'), findsOneWidget);
    expect(find.byType(AppSidebar), findsNothing);
  });

  testWidgets('téléphone, connexion : pas de barre du bas', (tester) async {
    await _start(tester, const Size(375, 812));
    appNavigatorKey.currentState!
        .pushNamedAndRemoveUntil('/login', (_) => false);
    await tester.pumpAndSettle();
    expect(find.text('connexion'), findsOneWidget);
    expect(find.byType(AppBottomBar), findsNothing);
  });

  testWidgets("un onglet de la barre ferme les pages et l'affiche",
      (tester) async {
    await _start(tester, const Size(1280, 800));
    appNavigatorKey.currentState!.pushNamed('/recipe');
    await tester.pumpAndSettle();
    appNavigatorKey.currentState!.pushNamed('/recipe');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fil'));
    await tester.pumpAndSettle();

    expect(find.text('recette'), findsNothing);
    expect(find.text('onglet 1'), findsOneWidget);
    expect(currentTab.value, 1);
  });
}
