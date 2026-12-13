import 'package:eco_diet_v0/app/app_navigation.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/utils/current_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_account.dart';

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

  testWidgets(
      "ordinateur : une seule barre, qui reste pendant qu'on change "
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
    expect(find.descendant(of: clip.first, matching: find.byType(AppSidebar)),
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

  testWidgets('déconnexion : plus aucune page derrière la connexion',
      (tester) async {
    await FakeAccount().signIn(tester);
    await _start(tester, const Size(1280, 800));
    await tester.tap(find.text('Profil'));
    appNavigatorKey.currentState!.pushNamed('/recipe');
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      await tester.tap(find.text('Déconnexion'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(EcoDietApi().isLoggedIn, isFalse);
    expect(find.text('connexion'), findsOneWidget);
    expect(appNavigatorKey.currentState!.canPop(), isFalse);
    expect(currentTab.value, AppTab.home.index);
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

  // Les mêmes onglets dans les deux barres, mais leurs propres icônes :
  // arrondies sur téléphone. (icône, icône de l'onglet affiché, nom)
  for (final (device, size, bar, tabs) in [
    (
      'ordinateur',
      const Size(1280, 800),
      AppSidebar,
      [
        (Icons.home_outlined, Icons.home, 'Accueil'),
        (Icons.dynamic_feed_outlined, Icons.dynamic_feed, 'Fil'),
        (Icons.favorite_border, Icons.favorite, 'Favoris'),
        (Icons.person_outline, Icons.person, 'Profil'),
      ]
    ),
    (
      'téléphone',
      const Size(375, 812),
      AppBottomBar,
      [
        (Icons.home_outlined, Icons.home_rounded, 'Accueil'),
        (Icons.dynamic_feed_outlined, Icons.dynamic_feed_rounded, 'Fil'),
        (Icons.favorite_border_rounded, Icons.favorite_rounded, 'Favoris'),
        (Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
      ]
    ),
  ]) {
    testWidgets('$device : ordre, noms et icônes des onglets', (tester) async {
      await _start(tester, size);
      final texts =
          find.descendant(of: find.byType(bar), matching: find.byType(Text));
      for (var shown = 0; shown < tabs.length; shown++) {
        final (icon, _, label) = tabs[shown];
        if (shown > 0) {
          await tester.tap(find.descendant(
              of: find.byType(bar), matching: find.byIcon(icon)));
          await tester.pumpAndSettle();
        }
        expect(find.text('onglet $shown'), findsOneWidget);
        expect([
          for (final i in tester.widgetList<Icon>(find.descendant(
              of: find.byType(bar), matching: find.byType(Icon))))
            if (i.icon != Icons.logout) i.icon,
        ], [
          for (final (i, tab) in tabs.indexed) i == shown ? tab.$2 : tab.$1,
        ]);
        expect([for (final t in tester.widgetList<Text>(texts)) t.data],
            contains(label));
        for (final (i, tab) in tabs.indexed) {
          expect(
              find.descendant(
                  of: find.byType(bar),
                  matching: find.byWidgetPredicate((w) =>
                      w is Semantics &&
                      w.properties.label == tab.$3 &&
                      w.properties.selected == (i == shown))),
              findsOneWidget,
              reason: tab.$3);
        }
      }
    });
  }

  testWidgets('ordinateur : le logo ramène à l accueil', (tester) async {
    await _start(tester, const Size(1280, 800));
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('onglet 3'), findsOneWidget);
    await tester.tap(find.text('Mangez naturellement'));
    await tester.pumpAndSettle();
    expect(find.text('onglet 0'), findsOneWidget);
  });

  for (final (w, h) in [(780.0, 360.0), (844.0, 390.0), (1280.0, 400.0)]) {
    testWidgets('téléphone couché, $w × $h : tout le menu est visible',
        (tester) async {
      await _start(tester, Size(w, h));
      expect(tester.takeException(), isNull);
      for (final label in [
        for (final tab in AppTab.values) tab.label,
        w < kWideSidebarBreakpoint ? 'Quitter' : 'Déconnexion',
      ]) {
        final text = tester.getRect(find.text(label));
        expect(text.top, greaterThanOrEqualTo(0), reason: label);
        expect(text.bottom, lessThanOrEqualTo(h), reason: label);
      }
    });
  }

  testWidgets('texte agrandi : le menu se resserre avant de défiler',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _start(tester, const Size(800, 465));
    expect(
        tester.getRect(find.text('Quitter')).bottom, lessThanOrEqualTo(465.0));
  });

  testWidgets('menu plus haut que l écran : il défile jusqu en bas',
      (tester) async {
    await _start(tester, const Size(800, 220));
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Quitter'), 50,
        scrollable: find.descendant(
            of: find.byType(AppSidebar), matching: find.byType(Scrollable)));
    await tester.pumpAndSettle();
    expect(
        tester.getRect(find.text('Quitter')).bottom, lessThanOrEqualTo(220.0));
  });
}
