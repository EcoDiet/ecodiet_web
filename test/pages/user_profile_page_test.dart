import 'dart:async';

import 'package:eco_diet_v0/models/public_profile.dart';
import 'package:eco_diet_v0/pages/user_profile/user_profile_page.dart';
import 'package:eco_diet_v0/pages/user_profile/user_profile_widgets.dart';
import 'package:eco_diet_v0/widgets/account/profile_avatar.dart';
import 'package:eco_diet_v0/widgets/recipe/recipe_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../helpers/fake_account.dart';
import '../helpers/screen.dart';

// La page d'un membre, sur un faux Supabase : son profil, s'abonner et se
// désabonner, ses listes, et son propre profil.

const _phone = Size(400, 900);
const _computer = Size(1280, 1000);
const _devices = [('téléphone', _phone), ('ordinateur', _computer)];

const _me = fakeAccountId;

/// Camille regarde le profil de Léa, que Tom suit et qui suit Zoé.
FakeAccount _account() => FakeAccount()
  ..publicProfile = {'user_id': _me, 'pseudo': 'camille'}
  ..members = {
    'lea': {
      'user_id': 'lea',
      'pseudo': 'lea',
      'bio': 'Cuisine du jardin.',
      'nb_recettes': 2,
    },
    'tom': {'user_id': 'tom', 'pseudo': 'tom'},
    'zoe': {'user_id': 'zoe', 'pseudo': 'zoe'},
  }
  ..follows = [
    (follower: 'tom', followed: 'lea'),
    (follower: 'lea', followed: 'zoe'),
  ]
  ..recipes = [
    {...fakeRecipeRow('r1', 'Gratin de chou', day: 1), 'auteur_id': 'lea'},
    {...fakeRecipeRow('r2', 'Dahl de lentilles', day: 5), 'auteur_id': 'lea'},
    {...fakeRecipeRow('r3', 'Soupe de potiron', day: 3), 'auteur_id': 'tom'},
  ];

/// Ouvre la page de [userId] ; les autres sont remplacées par leur adresse.
Future<void> _open(WidgetTester tester, FakeAccount account,
    {String? userId = 'lea',
    Size size = _computer,
    bool signedIn = true}) async {
  setScreenSize(tester, size);
  signedIn ? await account.signIn(tester) : account.connect(tester);
  await tester.pumpWidget(MaterialApp(
    // La police de l'app : celle des tests, très large, fausse les mesures.
    theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
    home: UserProfilePage(userId: userId),
    onGenerateRoute: (settings) => MaterialPageRoute<void>(
      builder: (_) => Scaffold(
          body: Text('page ${settings.name} ${settings.arguments ?? ''}')),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Compteur de l'en-tête : « 1 abonné ».
Finder _count(String text) => find.text(text, findRichText: true);

void main() {
  testWidgets('recettes d un membre : photos à la même hauteur, notées ou non',
      (tester) async {
    setScreenSize(tester, const Size(1280, 1000));
    final account = FakeAccount()
      ..publicProfile = {'user_id': fakeAccountId, 'pseudo': 'camille'}
      ..recipes = [
        {
          ...fakeRecipeRow('r1', 'Gratin de chou'),
          'note_moyenne': 4.5,
          'nb_notes': 2,
        },
        fakeRecipeRow('r2', 'Soupe de lentilles'),
      ];
    await account.signIn(tester);
    await tester.pumpWidget(
        const MaterialApp(home: UserProfilePage(userId: fakeAccountId)));
    await tester.pumpAndSettle();

    double photoHeight(String title) => tester
        .getSize(find
            .descendant(
                of: find.ancestor(
                    of: find.text(title), matching: find.byType(RecipeCard)),
                matching: find.byType(Stack))
            .first)
        .height;
    expect(find.textContaining('4,5 (2)'), findsOneWidget);
    expect(photoHeight('Soupe de lentilles'), photoHeight('Gratin de chou'));
  });

  for (final (device, size) in _devices) {
    testWidgets('profil d un membre, $device : pseudo, bio et ses recettes',
        (tester) async {
      await _open(tester, _account(), size: size);
      expect(find.text('@lea'), findsOneWidget);
      expect(find.text('Cuisine du jardin.'), findsOneWidget);
      expect(find.text("S'abonner"), findsOneWidget);
      expect(find.text('Modifier le profil'), findsNothing);
      expect(find.text("Compte officiel d'EcoDiet"), findsNothing);
      expect(find.text('Recettes'), findsOneWidget);
      expect(find.text('Dahl de lentilles'), findsOneWidget);
      expect(find.text('Gratin de chou'), findsOneWidget);
      expect(find.text('Soupe de potiron'), findsNothing);
      // La plus récente d'abord : à gauche, ou au-dessus sur téléphone.
      final newest = tester.getTopLeft(find.text('Dahl de lentilles'));
      final oldest = tester.getTopLeft(find.text('Gratin de chou'));
      expect(newest.dx + newest.dy, lessThan(oldest.dx + oldest.dy));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('compteurs : singulier et pluriel', (tester) async {
    await _open(
        tester,
        _account()
          ..follows = [
            (follower: 'tom', followed: 'lea'),
            (follower: 'zoe', followed: 'lea'),
            (follower: 'lea', followed: 'zoe'),
          ]);
    expect(_count('2 recettes'), findsOneWidget);
    expect(_count('2 abonnés'), findsOneWidget);
    expect(_count('1 abonnement'), findsOneWidget);
  });

  testWidgets('« Retour » : seulement s il y a une page derrière',
      (tester) async {
    await _open(tester, _account());
    expect(find.text('Retour'), findsNothing);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(navigator.push(MaterialPageRoute<void>(
        builder: (_) => const UserProfilePage(userId: 'tom'))));
    await tester.pumpAndSettle();
    expect(find.text('@tom'), findsOneWidget);
    await tapAndSettle(tester, find.text('Retour'));
    expect(find.text('@lea'), findsOneWidget);
  });

  for (final (device, size) in [
    ('petit téléphone', const Size(320, 568)),
    ('tablette couchée', const Size(800, 360)),
  ]) {
    testWidgets('textes longs et doublés, $device : rien ne déborde',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const pseudo = 'un_pseudo_vraiment_tres_long_30';
      final account = _account();
      account.members['lea']!
          .addAll({'pseudo': pseudo, 'bio': 'Longue bio. ' * 20});
      account.members['tom']!['pseudo'] = pseudo;
      await _open(tester, account..recipes.clear(), size: size);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(_count('1 abonné'));
      await tapAndSettle(tester, _count('1 abonné'));
      expect(find.text('Abonnés'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // La fenêtre du profil public, ouverte depuis sa propre page.
      await tester.pumpWidget(const SizedBox());
      account.publicProfile = {
        'user_id': _me,
        'pseudo': pseudo,
        'bio': 'Longue bio. ' * 20,
      };
      await _open(tester, account, userId: _me, size: size);
      await tester.ensureVisible(find.text('Modifier le profil'));
      await tapAndSettle(tester, find.text('Modifier le profil'));
      expect(find.text('Modifier mon profil public'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('lecteurs d écran : seuls le pseudo et « Recettes » sont titres',
      (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester, _account());
    for (final title in ['@lea', 'Recettes']) {
      expect(tester.getSemantics(find.bySemanticsLabel(title)),
          isSemantics(label: title, isHeader: true));
    }
    expect(find.bySemanticsLabel('Cuisine du jardin.'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('bio : pas plus large qu une colonne de texte', (tester) async {
    final account = _account();
    account.members['lea']!['bio'] = 'Longue bio. ' * 20;
    await _open(tester, account);
    expect(tester.getSize(find.textContaining('Longue bio')).width,
        lessThanOrEqualTo(620));
  });

  testWidgets('compte officiel : c est écrit', (tester) async {
    final account = _account();
    account.members['lea']!['officiel'] = true;
    await _open(tester, account);
    expect(find.text("Compte officiel d'EcoDiet"), findsOneWidget);
  });

  testWidgets('une carte ouvre la recette', (tester) async {
    await _open(tester, _account());
    await tapAndSettle(tester, find.text('Dahl de lentilles'));
    expect(find.textContaining('page /recipe'), findsOneWidget);
    expect(find.textContaining('id: r2'), findsOneWidget);
  });

  testWidgets('membre sans recette : le dit', (tester) async {
    await _open(tester, _account()..recipes.clear());
    expect(find.text("@lea n'a encore publié aucune recette."), findsOneWidget);
  });

  group('suivre', () {
    testWidgets('s abonner puis se désabonner : bouton et compteur',
        (tester) async {
      final account = _account();
      await _open(tester, account);
      expect(_count('1 abonné'), findsOneWidget);

      await tapAndSettle(tester, find.text("S'abonner"));
      expect(account.writes, ['POST abonnements {"suivi_id":"lea"}']);
      expect(find.text('Abonné'), findsOneWidget);
      expect(find.text("S'abonner"), findsNothing);
      expect(_count('2 abonnés'), findsOneWidget);

      await tapAndSettle(tester, find.text('Abonné'));
      expect(account.writes, hasLength(2));
      expect(account.writes.last, startsWith('DELETE abonnements'));
      // Seul son propre abonnement est retiré.
      expect(account.follows, [
        (follower: 'tom', followed: 'lea'),
        (follower: 'lea', followed: 'zoe'),
      ]);
      expect(find.text("S'abonner"), findsOneWidget);
      expect(_count('1 abonné'), findsOneWidget);
    });

    testWidgets('abonnement refusé : le dit, rien ne change', (tester) async {
      await _open(tester, _account()..acceptsFollows = false);
      await tapAndSettle(tester, find.text("S'abonner"));
      expect(
          find.text('Abonnement impossible pour le moment.'), findsOneWidget);
      expect(find.text("S'abonner"), findsOneWidget);
      expect(_count('1 abonné'), findsOneWidget);
    });

    testWidgets('désabonnement refusé : le dit, on reste abonné',
        (tester) async {
      final account = _account()..acceptsFollows = false;
      account.follows.add((follower: _me, followed: 'lea'));
      await _open(tester, account);
      await tapAndSettle(tester, find.text('Abonné'));
      expect(find.text('Désabonnement impossible : vérifie ta connexion.'),
          findsOneWidget);
      expect(find.text('Abonné'), findsOneWidget);
      expect(_count('2 abonnés'), findsOneWidget);
    });

    testWidgets('après un refus, on peut réessayer', (tester) async {
      final account = _account()..acceptsFollows = false;
      await _open(tester, account);
      await tapAndSettle(tester, find.text("S'abonner"));
      account.acceptsFollows = true;
      await tapAndSettle(tester, find.text("S'abonner"));
      expect(find.text('Abonné'), findsOneWidget);
    });

    testWidgets('sans pseudo public : le demande ; « Annuler » n abonne pas',
        (tester) async {
      final account = _account()..publicProfile = null;
      await _open(tester, account);
      await tapAndSettle(tester, find.text("S'abonner"));
      expect(find.text('Créer mon profil public'), findsOneWidget);
      expect(
          find.text("Pour t'abonner, choisis d'abord ton pseudo : "
              "c'est lui que verra @lea."),
          findsOneWidget);
      await tapAndSettle(tester, find.text('Annuler'));
      expect(find.text("S'abonner"), findsOneWidget);
      expect(account.writes, isEmpty);
    });

    testWidgets('sans pseudo public : le pseudo choisi, l abonnement part',
        (tester) async {
      final account = _account()..publicProfile = null;
      await _open(tester, account);
      await tapAndSettle(tester, find.text("S'abonner"));
      await tester.enterText(find.byType(TextField).first, 'camille');
      await tapAndSettle(tester, find.text('Enregistrer'));
      expect(find.text('Créer mon profil public'), findsNothing);
      expect(
          account.writes.where((w) => !w.startsWith('POST pseudo_disponible')),
          [
            startsWith('POST definir_profil'),
            'POST abonnements {"suivi_id":"lea"}',
          ]);
      expect(find.text('Abonné'), findsOneWidget);
    });
  });

  group('listes', () {
    testWidgets('abonnés : la liste ouvre le profil choisi', (tester) async {
      await _open(tester, _account());
      await tapAndSettle(tester, _count('1 abonné'));
      expect(find.text('Abonnés'), findsOneWidget);
      expect(find.text('@zoe'), findsNothing);
      await tapAndSettle(tester, find.text('@tom'));
      expect(find.textContaining('page /user'), findsOneWidget);
      expect(find.textContaining('id: tom'), findsOneWidget);
      // La liste est fermée : « Retour » ramène au profil de Léa.
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(find.text('Abonnés'), findsNothing);
      expect(find.text('@lea'), findsOneWidget);
    });

    testWidgets('longue liste : construite au fil du défilement',
        (tester) async {
      setScreenSize(tester, _phone);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProfileList(
              emptyText: '',
              load: Future.value([
                for (var i = 0; i < 500; i++)
                  PublicProfile(userId: 'm$i', pseudo: 'membre$i'),
              ]),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileAvatar, skipOffstage: false).evaluate().length,
          inInclusiveRange(5, 30));
      await tester.fling(find.text('@membre3'), const Offset(0, -300), 2000);
      await tester.pumpAndSettle();
      expect(find.text('@membre0'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('abonnements : les membres suivis', (tester) async {
      await _open(tester, _account());
      await tapAndSettle(tester, _count('1 abonnement'));
      expect(find.text('Abonnements'), findsOneWidget);
      expect(find.text('@zoe'), findsOneWidget);
      expect(find.text('@tom'), findsNothing);
    });

    testWidgets('sur téléphone, les compteurs ouvrent aussi leur liste',
        (tester) async {
      await _open(tester, _account(), size: _phone);
      await tapAndSettle(tester, _count('1 abonné'));
      expect(find.text('@tom'), findsOneWidget);
    });

    testWidgets('listes vides : le disent', (tester) async {
      await _open(tester, _account()..follows.clear());
      await tapAndSettle(tester, _count('0 abonné'));
      expect(find.text('Personne ne suit encore @lea.'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tapAndSettle(tester, _count('0 abonnement'));
      expect(find.text('@lea ne suit encore personne.'), findsOneWidget);
    });

    testWidgets('liste illisible : le dit', (tester) async {
      final account = _account();
      await _open(tester, account);
      account.followsReadable = false;
      await tapAndSettle(tester, _count('1 abonné'));
      expect(find.text('Liste indisponible : vérifie ta connexion.'),
          findsOneWidget);
    });
  });

  group('son propre profil', () {
    testWidgets('« Modifier le profil », pas « S abonner »', (tester) async {
      final account = _account()
        ..publicProfile = {
          'user_id': _me,
          'pseudo': 'camille',
          'bio': 'Bonjour.',
        };
      await _open(tester, account, userId: _me);
      expect(find.text('@camille'), findsOneWidget);
      expect(find.text("S'abonner"), findsNothing);
      expect(find.text('Abonné'), findsNothing);
      expect(
          find.text("Tu n'as encore publié aucune recette."), findsOneWidget);

      await tapAndSettle(tester, find.text('Modifier le profil'));
      expect(find.text('Modifier mon profil public'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'camille'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Bonjour.'), findsOneWidget);
    });
  });

  group('rien à montrer', () {
    testWidgets('chargement : attente', (tester) async {
      await _account().signIn(tester);
      await tester
          .pumpWidget(const MaterialApp(home: UserProfilePage(userId: 'lea')));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    for (final (reason, account, userId, signedIn, message) in [
      (
        'sans compte',
        _account(),
        'lea',
        false,
        'Connecte-toi pour voir les profils.'
      ),
      ('sans identifiant', _account(), null, true, 'Profil introuvable.'),
      (
        'membre sans pseudo public',
        _account()..publicProfile = null,
        'inconnu',
        true,
        "Ce membre n'a pas encore de profil public."
      ),
      (
        'profil illisible',
        _account()..publicProfileReadable = false,
        'lea',
        true,
        'Profil indisponible : vérifie ta connexion.'
      ),
      (
        'abonnement illisible',
        _account()..followsReadable = false,
        'lea',
        true,
        'Profil indisponible : vérifie ta connexion.'
      ),
    ]) {
      testWidgets('$reason : « $message »', (tester) async {
        await _open(tester, account, userId: userId, signedIn: signedIn);
        expect(find.text(message), findsOneWidget);
        expect(find.text("S'abonner"), findsNothing);
        expect(find.text('Recettes'), findsNothing);
      });
    }
  });
}
