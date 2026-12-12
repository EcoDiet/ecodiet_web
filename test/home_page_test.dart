import 'package:eco_diet_v0/models/taste_profile.dart';
import 'package:eco_diet_v0/pages/home/quiz_card.dart';
import 'package:eco_diet_v0/pages/home/recipe_card.dart';
import 'package:eco_diet_v0/pages/home_page.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'fake_account.dart';

// L'accueil entier, avec un compte connecté : parties, ordre, textes et
// actions. `home_controller_test.dart` couvre la logique.

const _phone = Size(400, 900);
const _computer = Size(1400, 1000);
const _devices = [('téléphone', _phone), ('ordinateur', _computer)];

Map<String, dynamic> _recipe(int i, {String title = 'Recette'}) => {
      ...fakeRecipeRow('r$i', '$title $i'),
      'type_plat': 'Plat principal',
      'regime': 'vegetarian',
      'ingredients': ['tomate'],
      'auteur_pseudo': 'ecodiet',
      'auteur_officiel': true,
      'note_moyenne': 4.5,
      'nb_notes': 12,
    };

FakeAccount _account({int recipes = 3}) => FakeAccount()
  ..user = {'prenom': 'Camille', 'nom': 'Martin'}
  ..publicProfile = {'user_id': fakeAccountId, 'pseudo': 'camille'}
  ..recipes = [for (var i = 1; i <= recipes; i++) _recipe(i)]
  ..quizzes = [
    {'quiz_id': 7, 'title': 'Les saisons', 'description': 'Quel mois ?'},
  ];

/// Goûts enregistrés après un swipe : la première recette aimée.
const _tastes = TasteProfile(votes: [SwipeVote('r1', SwipeVerdict.like)]);

/// Ouvre l'accueil ; les autres pages sont remplacées par leur adresse.
Future<void> _open(WidgetTester tester, FakeAccount account, Size size,
    {TasteProfile? tastes}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await account.signIn(tester);
  if (tastes != null) {
    await tester.runAsync(() => EcoDietApi().saveTasteProfile(tastes));
  }
  await tester.pumpWidget(MaterialApp(
    // La police de l'app : celle des tests, très large, fausse les mesures.
    theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
    home: const HomePage(),
    onGenerateRoute: (settings) => MaterialPageRoute<bool>(
      builder: (_) => Scaffold(
          body: Text('page ${settings.name} ${settings.arguments ?? ''}')),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await tester.pumpAndSettle();
}

void main() {
  for (final (device, size) in _devices) {
    final phone = size == _phone;

    group('sur $device', () {
      testWidgets('toutes les parties, dans l ordre', (tester) async {
        await _open(tester, _account(), size);
        final parts = [
          'Bonjour Camille 👋',
          'Qu\'est-ce qui te fait envie ?',
          'Juste pour toi',
          'Nos recettes (3)',
          'Teste tes connaissances',
          'Les saisons',
        ];
        for (var i = 1; i < parts.length; i++) {
          expect(tester.getTopLeft(find.text(parts[i])).dy,
              greaterThan(tester.getTopLeft(find.text(parts[i - 1])).dy),
              reason: '« ${parts[i]} » sous « ${parts[i - 1]} »');
        }
        expect(find.text('Mangez sainement, naturellement'),
            phone ? findsNothing : findsOneWidget);
        expect(find.text('Rechercher une recette…'), findsOneWidget);
        expect(find.text('@ecodiet'), findsWidgets);
        expect(find.text('4,5 (12)'), findsWidgets);
        expect(find.text('Jouer'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('sans goûts : invitation ; avec : « Affiner » et les goûts',
          (tester) async {
        await _open(tester, _account(), size);
        expect(find.text('Affiner'), findsNothing);
        await _tap(tester, find.text('C\'est parti'));
        expect(find.textContaining('page /taste'), findsOneWidget);
      });

      testWidgets('avec des goûts : « Affiner » et les ingrédients préférés',
          (tester) async {
        await _open(tester, _account(), size, tastes: _tastes);
        expect(find.text('C\'est parti'), findsNothing);
        expect(find.textContaining('Selon tes goûts : Tomate'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await _tap(tester, find.text('Affiner'));
        expect(find.textContaining('page /taste'), findsOneWidget);
      });

      testWidgets('recherche sans résultat : le dit, puis s efface',
          (tester) async {
        await _open(tester, _account(), size);
        await tester.enterText(find.byType(TextField), 'zzz');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expect(find.text('Aucune recette trouvée pour "zzz" avec ces filtres.'),
            findsOneWidget);
        expect(find.textContaining('Nos recettes'), findsNothing);
        expect(find.text('Teste tes connaissances'), findsNothing);
        expect(tester.takeException(), isNull);

        await _tap(tester, find.byIcon(Icons.close));
        expect(find.text('Nos recettes (3)'), findsOneWidget);
        expect(find.text('zzz'), findsNothing);
      });

      testWidgets('filtres : panneau, validation et nombre sur le bouton',
          (tester) async {
        await _open(tester, _account(), size);
        await _tap(tester, find.byTooltip('Ouvrir les filtres'));
        expect(find.text('Filtres'), findsOneWidget);
        await _tap(tester, find.text('Végétarien'));
        await _tap(tester, find.text('Voir 3 recettes'));
        expect(find.text('Filtres'), findsNothing);
        expect(find.text('1'), findsOneWidget);
        expect(find.text('Juste pour toi'), findsNothing);
        expect(find.text('Nos recettes (3)'), findsOneWidget);
      });

      testWidgets('tri : sans objectif, celui de l objectif n est pas proposé',
          (tester) async {
        await _open(tester, _account(), size);
        await _tap(tester, find.byTooltip('Trier les recettes'));
        expect(find.text('Trier par'), findsOneWidget);
        expect(find.text('Adaptées à mon objectif'), findsNothing);
        await _tap(tester, find.text('Plus rapides'));
        // Sur ordinateur, le tri est aussi écrit sur le bouton.
        expect(find.text('Plus rapides'), findsNWidgets(phone ? 1 : 2));
      });

      testWidgets('tri par objectif proposé quand il y en a un',
          (tester) async {
        await _open(tester, _account()..user['objectif'] = 'eat_healthy', size);
        await _tap(tester, find.byTooltip('Trier les recettes'));
        expect(find.text('Adaptées à mon objectif'), findsOneWidget);
      });

      testWidgets('publier : la page, ou le pseudo à choisir avant',
          (tester) async {
        final account = _account();
        await _open(tester, account, size);
        await _tap(tester, find.byTooltip('Publier une recette'));
        expect(find.textContaining('page /publish'), findsOneWidget);
        await _back(tester);

        account.publicProfile = null;
        await _tap(tester, find.byTooltip('Publier une recette'));
        expect(
            find.textContaining('choisis-le avant de publier'), findsOneWidget);
      });

      testWidgets('ouvrir une recette, « Voir tout » et un quiz',
          (tester) async {
        await _open(tester, _account(), size);
        await _tap(tester, find.byType(RecipeCard).first);
        expect(find.textContaining('page /recipe {id: r1, title: Recette 1'),
            findsOneWidget);
        await _back(tester);

        await _tap(tester, find.text('Les saisons'));
        expect(
            find.text('page /quiz '
                '{id: 7, title: Les saisons, description: Quel mois ?}'),
            findsOneWidget);
        await _back(tester);

        await _tap(tester, find.text('Voir tout'));
        expect(find.text('Juste pour toi'), findsOneWidget);
        expect(find.byType(RecipeCard), findsWidgets);
        await _tap(
            tester, phone ? find.byTooltip('Retour') : find.text('Retour'));
        expect(find.text('Nos recettes (3)'), findsOneWidget);
      });

      testWidgets('pages de 25 : suivant, précédent', (tester) async {
        await _open(tester, _account(recipes: 30), size);
        expect(find.text('Page 1 / 2'), findsOneWidget);
        await _tap(tester, find.text('Précédent'));
        expect(find.text('Page 1 / 2'), findsOneWidget);
        await _tap(tester, find.text('Suivant'));
        expect(find.text('Page 2 / 2'), findsOneWidget);
        await _tap(tester, find.text('Précédent'));
        expect(find.text('Page 1 / 2'), findsOneWidget);
      });

      testWidgets('catalogue illisible : un message à la place de la page',
          (tester) async {
        await _open(tester, _account()..recipesReadable = false, size);
        expect(
            find.text('Les recettes n\'ont pas pu être chargées. '
                'Réessaie dans quelques instants.'),
            findsOneWidget);
        expect(find.byType(RecipeCard), findsNothing);
      });
    });
  }

  for (final (name, size, scale) in [
    ('petit téléphone', const Size(320, 700), 1.0),
    ('téléphone, texte agrandi', const Size(390, 800), 1.5),
    ('fenêtre étroite', const Size(690, 900), 1.0),
    ('petite fenêtre d ordinateur', const Size(800, 900), 1.0),
    ('ordinateur, texte agrandi', const Size(1280, 900), 1.5),
  ]) {
    testWidgets('$name : rien ne déborde', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      // Avec et sans goûts : « Affiner » ou l'invitation.
      for (final tastes in [null, _tastes]) {
        await _open(tester, _account(recipes: 30), size, tastes: tastes);
        expect(tester.takeException(), isNull);
      }
      await _tap(tester, find.byTooltip('Ouvrir les filtres'));
      expect(tester.takeException(), isNull);
    });
  }

  for (final (device, size) in _devices) {
    testWidgets('$device : changer de page ramène au titre, trier en haut',
        (tester) async {
      await _open(tester, _account(recipes: 60), size);
      final position = tester
          .state<ScrollableState>(find
              .descendant(
                  of: find.byType(SingleChildScrollView),
                  matching: find.byType(Scrollable))
              .first)
          .position;
      final top = tester.getTopLeft(find.byType(SingleChildScrollView)).dy;

      await _tap(tester, find.text('Suivant'));
      expect(tester.getTopLeft(find.text('Nos recettes (60)')).dy,
          inInclusiveRange(top, top + 40));

      await _tap(tester, find.byTooltip('Trier les recettes'));
      await _tap(tester, find.text('De A à Z'));
      expect(position.pixels, 0);
    });
  }

  testWidgets('petite fenêtre d ordinateur : le slogan, pas la date',
      (tester) async {
    await _open(tester, _account(), const Size(800, 900));
    expect(find.text('Mangez sainement, naturellement'), findsOneWidget);
  });

  testWidgets('téléphone couché, clavier ouvert : des résultats visibles',
      (tester) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await _open(tester, _account(), const Size(780, 360));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(SingleChildScrollView)).height,
        greaterThan(40));
  });

  testWidgets('quiz : un seul arrêt au clavier', (tester) async {
    await _open(tester, _account(), _computer);
    final stops = FocusManager.instance.rootScope.traversalDescendants.where(
        (node) =>
            node.context!.findAncestorWidgetOfExactType<QuizCard>() != null);
    expect(stops, hasLength(1));
  });
}
