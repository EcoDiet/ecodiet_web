import 'package:eco_diet_v0/main.dart' as app;
import 'package:eco_diet_v0/pages/create_account/create_account_page.dart';
import 'package:eco_diet_v0/pages/folder/folder_page.dart';
import 'package:eco_diet_v0/pages/login/reset_password_page.dart';
import 'package:eco_diet_v0/pages/login/login_page.dart';
import 'package:eco_diet_v0/pages/profile/profile_page.dart';
import 'package:eco_diet_v0/pages/publish_recipe/publish_recipe_page.dart';
import 'package:eco_diet_v0/pages/quiz/quiz_page.dart';
import 'package:eco_diet_v0/pages/recipe_infos/recipe_infos_page.dart';
import 'package:eco_diet_v0/pages/taste/taste_swipe_page.dart';
import 'package:eco_diet_v0/pages/user_profile/user_profile_page.dart';
import 'package:eco_diet_v0/app/app_navigation.dart';
import 'package:eco_diet_v0/utils/current_tab.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_account.dart';

// L'app entière, avec ses vraies pages et ses vraies adresses, sur un faux
// Supabase : démarrage, liens, arguments des pages, onglets.
//
// Non couvert : le démarrage réussi de `BootstrapApp`, qui demande l'adresse
// et la clé du projet à la compilation et une vraie initialisation de
// Supabase.

const _devices = [
  ('téléphone', Size(400, 900)),
  ('ordinateur', Size(1400, 1000)),
];

const _me = fakeAccountId;

FakeAccount _account() => FakeAccount()
  ..publicProfile = {'user_id': _me, 'pseudo': 'camille'}
  ..members = {
    'lea': {'user_id': 'lea', 'pseudo': 'lea', 'bio': 'Cuisine du jardin.'},
  }
  ..recipes = [
    {
      ...fakeRecipeRow('r1', 'Nouilles sautées'),
      'auteur_id': 'lea',
      'auteur_pseudo': 'lea',
    },
  ]
  ..recipeDetails = [fakeRecipeDetailsRow()]
  ..quizzes = [
    {'quiz_id': 7, 'title': 'Les saisons'},
  ]
  ..quizQuestions = [
    fakeQuizQuestion(1, 'Quel légume pousse en été ?', ['Poireau', 'Tomate'],
        correct: 1),
  ];

/// Exécute `main()`, première image comprise. Elle reprend l'heure de l'image
/// précédente : on en affiche une, sinon ce serait celle du test d'avant.
Future<void> _main(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  app.main();
}

/// Lance l'app comme `main()` à l'adresse [route], puis montre ses pages.
/// Sans adresse de Supabase, `main()` s'arrête sur son écran d'erreur : on
/// affiche ensuite [app.MyApp], avec le compte déjà branché.
Future<void> _launch(WidgetTester tester,
    {FakeAccount? account,
    bool signedIn = true,
    String route = '/',
    Size size = const Size(400, 900)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final fake = account ?? _account();
  signedIn ? await fake.signIn(tester) : fake.connect(tester);

  final dispatcher = tester.platformDispatcher;
  dispatcher.defaultRouteNameTestValue = route;
  addTearDown(dispatcher.clearDefaultRouteNameTestValue);
  await _main(tester);
  // L'écran de chargement ne connaît que « / » : Flutter le signale (en mode
  // debug seulement), puis il remet l'adresse du navigateur à « / ».
  expect(
      tester.takeException(),
      route == '/'
          ? isNull
          : predicate((e) => '$e'.contains('navigate to initial route')));
  dispatcher.defaultRouteNameTestValue = '/';
  await tester.pumpAndSettle();
  await tester.pumpWidget(const app.MyApp());
  await tester.pumpAndSettle();
}

/// Ouvre une page par son adresse, comme le font les autres pages.
Future<void> _go(WidgetTester tester, String route,
    [Map<String, dynamic>? arguments]) async {
  appNavigatorKey.currentState!.pushNamed(route, arguments: arguments);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Onglet de la barre : écrit sur ordinateur, parfois réduit à son icône (avec
/// son nom pour les lecteurs d'écran) sur téléphone.
Finder _tab(String label) => find.byType(AppSidebar).evaluate().isNotEmpty
    ? find.descendant(of: find.byType(AppSidebar), matching: find.text(label))
    : find.descendant(
        of: find.byType(AppBottomBar), matching: find.bySemanticsLabel(label));

void main() {
  setUp(() {
    currentTab.value = 0;
    appPageTracker.reset();
  });

  group('démarrage', () {
    testWidgets('configuration absente : attente, puis message d erreur',
        (tester) async {
      await _main(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.textContaining('Erreur au démarrage d\'EcoDiet'),
          findsOneWidget);
    });

    testWidgets('connecté : l accueil', (tester) async {
      await _launch(tester);
      expect(find.textContaining('Bonjour Camille'), findsOneWidget);
    });

    testWidgets('sans compte : la connexion', (tester) async {
      await _launch(tester, signedIn: false);
      expect(find.byType(LoginPage), findsOneWidget);
    });
  });

  group('lien ouvert dans le navigateur', () {
    for (final signedIn in [true, false]) {
      final who = signedIn ? 'connecté' : 'sans compte';

      testWidgets('lien de l e-mail, $who : nouveau mot de passe',
          (tester) async {
        await _launch(tester,
            route: '/reset_password?token=abc123', signedIn: signedIn);
        expect(
            tester
                .widget<ResetPasswordPage>(find.byType(ResetPasswordPage))
                .token,
            'abc123');
        expect(find.widgetWithText(TextField, 'Nouveau mot de passe'),
            findsOneWidget);
        // Ni barre de navigation, ni page en dessous.
        expect(find.byType(AppBottomBar), findsNothing);
        expect(appNavigatorKey.currentState!.canPop(), isFalse);
      });

      // Ces pages attendent des arguments, ou n'existent pas.
      for (final route in ['/recipe', '/user', '/quiz', '/publish', '/rien']) {
        testWidgets('$route, $who : la page de départ', (tester) async {
          await _launch(tester, route: route, signedIn: signedIn);
          expect(
              find.byType(LoginPage), signedIn ? findsNothing : findsOneWidget);
          expect(find.textContaining('Bonjour Camille'),
              signedIn ? findsOneWidget : findsNothing);
        });
      }
    }

    testWidgets('lien sans jeton : incomplet', (tester) async {
      await _launch(tester, route: '/reset_password', signedIn: false);
      expect(find.textContaining('Ce lien est incomplet'), findsOneWidget);
    });

    for (final (route, page) in [
      ('/login', LoginPage),
      ('/create_account', CreateAccountPage),
      ('/profile', ProfilePage),
      ('/taste', TasteSwipePage),
    ]) {
      testWidgets('$route : sa page', (tester) async {
        await _launch(tester, route: route);
        expect(find.byType(page), findsOneWidget);
      });
    }

    testWidgets('/home : l accueil', (tester) async {
      await _launch(tester, route: '/home');
      expect(find.textContaining('Bonjour Camille'), findsOneWidget);
    });
  });

  group('adresses et arguments', () {
    testWidgets('/recipe : la recette demandée', (tester) async {
      await _launch(tester);
      await _go(tester, '/recipe',
          {'id': 'r1', 'title': 'Nouilles', 'description': 'plat principal'});
      final page = tester.widget<RecipeInfosPage>(find.byType(RecipeInfosPage));
      expect((page.id, page.description), ('r1', 'plat principal'));
      expect(find.text('Nouilles sautées'), findsWidgets);
    });

    testWidgets('/user : le membre demandé', (tester) async {
      await _launch(tester);
      await _go(tester, '/user', {'id': 'lea'});
      expect(find.text('Cuisine du jardin.'), findsOneWidget);
    });

    testWidgets('/quiz : le quiz demandé et son titre', (tester) async {
      await _launch(tester);
      await _go(tester, '/quiz', {'id': '7', 'title': 'Mon quiz'});
      expect(find.text('Mon quiz'), findsOneWidget);
      expect(find.text('Quel légume pousse en été ?'), findsOneWidget);
    });

    testWidgets('/folder : le dossier demandé, son nom et sa couleur',
        (tester) async {
      await _launch(tester);
      await _go(tester, '/folder',
          {'id': '3', 'label': 'Pique-nique', 'color': Colors.teal});
      final page = tester.widget<FolderPage>(find.byType(FolderPage));
      expect((page.id, page.color), ('3', Colors.teal));
      expect(find.text('Pique-nique'), findsOneWidget);
    });

    testWidgets('sans arguments : pas de plantage', (tester) async {
      await _launch(tester);
      for (final (route, page) in [
        ('/recipe', RecipeInfosPage),
        ('/user', UserProfilePage),
        ('/quiz', QuizPage),
        ('/folder', FolderPage),
        ('/publish', PublishRecipePage),
        ('/taste', TasteSwipePage),
        ('/profile', ProfilePage),
        ('/create_account', CreateAccountPage),
        ('/login', LoginPage),
      ]) {
        await _go(tester, route);
        expect(find.byType(page), findsOneWidget, reason: route);
        expect(tester.takeException(), isNull, reason: route);
      }
    });
  });

  for (final (device, size) in _devices) {
    testWidgets('les quatre onglets, $device', (tester) async {
      await _launch(tester, size: size);
      for (final (label, shown) in [
        ('Fil', 'Les nouvelles recettes des membres que tu suis'),
        ('Favoris', 'Aucun favori'),
        ('Profil', 'Modifier mes infos'),
        ('Accueil', 'Bonjour Camille'),
      ]) {
        await _tap(tester, _tab(label));
        expect(find.textContaining(shown), findsWidgets, reason: label);
        expect(tester.takeException(), isNull, reason: label);
      }
    });

    testWidgets('un onglet ferme la page ouverte, $device', (tester) async {
      await _launch(tester, size: size);
      await _go(tester, '/recipe', {'id': 'r1'});
      await _tap(tester, _tab('Fil'));
      expect(find.byType(RecipeInfosPage), findsNothing);
      expect(find.text('Les nouvelles recettes des membres que tu suis'),
          findsOneWidget);
    });
  }

  // Depuis le profil sur téléphone, depuis la barre sur ordinateur.
  for (final (device, size) in _devices) {
    testWidgets('déconnexion, $device : la prochaine fois, l accueil',
        (tester) async {
      await _launch(tester, size: size);
      await _tap(tester, _tab('Profil'));
      expect(currentTab.value, 3);
      final bar = find.byType(AppSidebar);
      final button = bar.evaluate().isEmpty
          ? find.text('Déconnexion')
          : find.descendant(of: bar, matching: find.text('Déconnexion'));
      await tester.runAsync(() async {
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(currentTab.value, 0);
    });
  }

  testWidgets('du fil au profil, s abonner : le fil se met à jour',
      (tester) async {
    await _launch(tester);
    await _tap(tester, _tab('Fil'));
    expect(find.textContaining('Ton fil est vide'), findsOneWidget);
    await _tap(tester, find.text('@lea'));
    await _tap(tester, find.text("S'abonner"));
    appNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.textContaining('Ton fil est vide'), findsNothing);
    expect(find.text('Tu as vu la recette de ton fil.'), findsOneWidget);
  });
}
