import 'package:eco_diet_v0/pages/feed/feed_page.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/favorites_service.dart';
import 'package:eco_diet_v0/utils/text_labels.dart' show notSavedMessage;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../helpers/fake_account.dart';
import '../helpers/screen.dart';

// Le fil entier, sur un faux Supabase : sans compte, sans abonnement, avec
// des recettes suivies, en panne. `feed_post_test.dart` couvre une recette.

const _devices = [
  ('téléphone', Size(400, 900)),
  ('ordinateur', Size(1400, 1000)),
];

const _suggestions = 'Dernières recettes des membres';
const _me = fakeAccountId;

Map<String, dynamic> _recipe(String id, String title, String author,
        {required int day}) =>
    {
      ...fakeRecipeRow(id, title, day: day),
      'type_plat': 'Plat principal',
      'auteur_id': author,
      'auteur_pseudo': author,
      'auteur_officiel': author == 'ecodiet',
    };

/// Camille ne suit personne ; Léa, Tom, Camille et le compte officiel ont
/// publié.
FakeAccount _account() => FakeAccount()
  ..publicProfile = {'user_id': _me, 'pseudo': 'camille'}
  ..recipes = [
    _recipe('r1', 'Gratin de chou', 'lea', day: 1),
    _recipe('r2', 'Dahl de lentilles', 'lea', day: 5),
    _recipe('r3', 'Soupe de potiron', 'tom', day: 3),
    _recipe('r4', 'Ma tarte', _me, day: 4),
    _recipe('r5', 'Ratatouille officielle', 'ecodiet', day: 6),
  ];

/// Ouvre le fil ; les autres pages sont remplacées par leur adresse.
Future<void> _open(WidgetTester tester, FakeAccount account,
    {Size size = const Size(400, 900), bool signedIn = true}) async {
  setScreenSize(tester, size);
  signedIn ? await account.signIn(tester) : account.connect(tester);
  FavoritesService().clear();
  await tester.pumpWidget(MaterialApp(
    // La police de l'app : celle des tests, très large, fausse les mesures.
    theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
    home: const FeedPage(),
    onGenerateRoute: (settings) => MaterialPageRoute<void>(
      builder: (_) => Scaffold(
          body: Text('page ${settings.name} ${settings.arguments ?? ''}')),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Touche un cœur et attend son enregistrement : `EcoDietApi()` garde sa file
/// d'envois d'un test à l'autre, elle n'avance que dans `runAsync`.
Future<void> _tapHeart(WidgetTester tester, String tooltip) async {
  await tester.ensureVisible(find.byTooltip(tooltip));
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    await tester.tap(find.byTooltip(tooltip));
    await pumpEventQueue();
  });
  await tester.pumpAndSettle();
}

/// Les titres sont affichés dans cet ordre, de haut en bas.
void _expectOrder(WidgetTester tester, List<String> titles) {
  for (var i = 1; i < titles.length; i++) {
    expect(tester.getTopLeft(find.text(titles[i])).dy,
        greaterThan(tester.getTopLeft(find.text(titles[i - 1])).dy),
        reason: '« ${titles[i]} » sous « ${titles[i - 1]} »');
  }
}

void main() {
  // Créée hors des tests, pour que sa file d'envois ne reste pas bloquée dans
  // l'horloge simulée du premier (voir _tapHeart).
  EcoDietApi();

  testWidgets('sans compte : invitation à se connecter', (tester) async {
    await _open(tester, _account(), signedIn: false);
    expect(
        find.text('Connecte-toi pour suivre des membres et voir leurs recettes '
            'ici.'),
        findsOneWidget);
    expect(find.text(_suggestions), findsNothing);
    expect(find.text('Dahl de lentilles'), findsNothing);

    await tapAndSettle(tester, find.text('Se connecter'));
    expect(find.textContaining('page /login'), findsOneWidget);
  });

  testWidgets('lecteurs d écran : « Fil » est un titre à lui seul',
      (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, _account());
    for (final title in ['Fil', _suggestions]) {
      expect(tester.getSemantics(find.bySemanticsLabel(title)),
          isSemantics(label: title, isHeader: true));
    }
    handle.dispose();
  });

  testWidgets('chargement : attente, sans dire que le fil est vide',
      (tester) async {
    final account = _account();
    await account.signIn(tester);
    await tester.pumpWidget(const MaterialApp(home: FeedPage()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.textContaining('Ton fil est vide'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  for (final (device, size) in _devices) {
    group('sur $device', () {
      testWidgets(
          'sans abonnement : le dit et propose les dernières recettes '
          'des autres membres', (tester) async {
        await _open(tester, _account(), size: size);
        expect(find.textContaining('Ton fil est vide'), findsOneWidget);
        _expectOrder(tester, [
          _suggestions,
          'Dahl de lentilles',
          'Soupe de potiron',
          'Gratin de chou',
        ]);
        // Ni les siennes, ni celles du compte officiel.
        expect(find.text('Ma tarte'), findsNothing);
        expect(find.text('Ratatouille officielle'), findsNothing);
        expect(find.textContaining('Tu as vu'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('avec des abonnements : seulement les recettes suivies',
          (tester) async {
        final account = _account()
          ..follows = [(follower: _me, followed: 'lea')];
        await _open(tester, account, size: size);
        _expectOrder(tester, [
          'Fil',
          'Dahl de lentilles',
          'Gratin de chou',
          'Tu as vu les 2 recettes de ton fil.',
        ]);
        expect(find.text('@lea'), findsNWidgets(2));
        expect(find.text('Soupe de potiron'), findsNothing);
        expect(find.textContaining('Ton fil est vide'), findsNothing);
        expect(find.text(_suggestions), findsNothing);
        expect(tester.takeException(), isNull);
      });
    });
  }

  for (final (device, size) in [
    ('petit téléphone', const Size(320, 568)),
    ('tablette couchée', const Size(800, 360)),
  ]) {
    testWidgets('noms longs et texte doublé, $device : rien ne déborde',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const author = 'un_pseudo_vraiment_tres_long_30';
      const title = 'Gratin de chou-fleur rôti aux épices douces et noisettes';
      final account = _account()
        ..recipes = [_recipe('r1', title, author, day: 1)];
      for (final signedIn in [false, true]) {
        // Page neuve à chaque fois, sinon l'ancienne garderait son contenu.
        await tester.pumpWidget(const SizedBox());
        await _open(tester, account, size: size, signedIn: signedIn);
        expect(tester.takeException(), isNull);
      }
      expect(find.textContaining('Ton fil est vide'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      account.follows = [(follower: _me, followed: author)];
      await _open(tester, account, size: size);
      await tester.ensureVisible(find.text(title));
      await tester.pumpAndSettle();
      expect(find.text('@$author'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('titre long sur un petit téléphone : en entier', (tester) async {
    const title = 'Gratin de chou-fleur rôti aux épices douces et noisettes';
    final account = _account()
      ..recipes = [_recipe('r1', title, 'tom', day: 1)]
      ..follows = [(follower: _me, followed: 'tom')];
    await _open(tester, account, size: const Size(320, 568));
    final text = tester.renderObject<RenderParagraph>(find.descendant(
        of: find.text(title, skipOffstage: false),
        matching: find.byType(RichText, skipOffstage: false)));
    expect(text.didExceedMaxLines, isFalse);
  });

  testWidgets('une seule recette suivie : fin du fil au singulier',
      (tester) async {
    await _open(
        tester, _account()..follows = [(follower: _me, followed: 'tom')]);
    expect(find.text('Soupe de potiron'), findsOneWidget);
    expect(find.text('Tu as vu la recette de ton fil.'), findsOneWidget);
  });

  testWidgets('compte officiel suivi : ses recettes sont dans le fil',
      (tester) async {
    await _open(
        tester, _account()..follows = [(follower: _me, followed: 'ecodiet')]);
    expect(find.text('Ratatouille officielle'), findsOneWidget);
  });

  testWidgets('ni abonnement ni recette de membre : pas de suggestions',
      (tester) async {
    final account = _account();
    account.recipes.removeWhere((r) => r['auteur_officiel'] != true);
    await _open(tester, account);
    expect(find.textContaining('Ton fil est vide'), findsOneWidget);
    expect(find.text(_suggestions), findsNothing);
  });

  testWidgets('abonnements illisibles : le dit, puis « Réessayer »',
      (tester) async {
    final account = _account()
      ..follows = [(follower: _me, followed: 'lea')]
      ..followsReadable = false;
    await _open(tester, account);
    expect(
        find.text('Fil indisponible : vérifie ta connexion.'), findsOneWidget);
    expect(find.textContaining('Ton fil est vide'), findsNothing);

    account.followsReadable = true;
    await tapAndSettle(tester, find.text('Réessayer'));
    expect(find.text('Dahl de lentilles'), findsOneWidget);
    expect(find.textContaining('Fil indisponible'), findsNothing);
  });

  testWidgets('tirer vers le bas : le fil est relu', (tester) async {
    final account = _account()..follows = [(follower: _me, followed: 'lea')];
    await _open(tester, account);
    account.follows.insert(0, (follower: _me, followed: 'tom'));
    await tester.fling(find.text('Fil'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    _expectOrder(
        tester, ['Dahl de lentilles', 'Soupe de potiron', 'Gratin de chou']);
  });

  testWidgets('la recette s ouvre par la photo et par le titre',
      (tester) async {
    await _open(
        tester, _account()..follows = [(follower: _me, followed: 'tom')]);
    for (final target in [
      find.bySemanticsLabel('Ouvrir la recette Soupe de potiron'),
      find.text('Soupe de potiron'),
    ]) {
      await tapAndSettle(tester, target);
      expect(find.textContaining('page /recipe'), findsOneWidget);
      expect(find.textContaining('id: r3'), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('le pseudo ouvre le profil de l auteur', (tester) async {
    await _open(
        tester, _account()..follows = [(follower: _me, followed: 'tom')]);
    await tapAndSettle(tester, find.text('@tom'));
    expect(find.textContaining('page /user'), findsOneWidget);
    expect(find.textContaining('id: tom'), findsOneWidget);
  });

  testWidgets('favori : ajouté, enregistré, puis retiré', (tester) async {
    final account = _account()..follows = [(follower: _me, followed: 'tom')];
    await _open(tester, account);
    await _tapHeart(tester, 'Ajouter aux favoris');
    expect(find.byTooltip('Retirer des favoris'), findsOneWidget);
    expect(account.writes.single, startsWith('POST user_state '));
    expect(account.writes.single, contains('"favorites":["r3"]'));
    expect(find.text(notSavedMessage), findsNothing);

    await _tapHeart(tester, 'Retirer des favoris');
    expect(find.byTooltip('Ajouter aux favoris'), findsOneWidget);
    expect(account.writes, hasLength(2));
    expect(account.writes.last, isNot(contains('r3')));
  });

  testWidgets('favori refusé : le cœur revient et un message le dit',
      (tester) async {
    final account = _account()
      ..follows = [(follower: _me, followed: 'tom')]
      ..acceptsState = false;
    await _open(tester, account);
    await _tapHeart(tester, 'Ajouter aux favoris');
    expect(find.byTooltip('Ajouter aux favoris'), findsOneWidget);
    expect(find.text(notSavedMessage), findsOneWidget);
  });
}
