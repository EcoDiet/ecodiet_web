import 'package:eco_diet_v0/models/user.dart';
import 'package:eco_diet_v0/pages/profile/folders_section.dart';
import 'package:eco_diet_v0/pages/profile/my_recipes_section.dart';
import 'package:eco_diet_v0/pages/profile/preferences_section.dart';
import 'package:eco_diet_v0/pages/profile/profile_page.dart';
import 'package:eco_diet_v0/rules/goal_fit.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/utils/text_labels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_account.dart';

// La page profil entière, avec un compte connecté : parties, ordre, textes et
// actions. `profile_controller_test.dart` couvre la logique et les dossiers.

const _phone = Size(400, 900);
const _computer = Size(1400, 1000);
const _devices = [('téléphone', _phone), ('ordinateur', _computer)];

/// Compte avec un peu de tout.
FakeAccount _fullAccount() => FakeAccount()
  ..state = {
    'favorites': ['r1', 'r2'],
    'folders': [
      fakeFolder(1, 'Apéros', 0xFFFF9800),
      fakeFolder(2, 'Batch cooking', 0xFF4CAF50),
    ],
    'folder_recipes': {
      '1': ['r1'],
      '2': ['r1', 'r2'],
    },
  }
  ..publicProfile = {
    'user_id': fakeAccountId,
    'pseudo': 'camille',
    'bio': 'Cuisine du marché.',
    'photo': null,
    'nb_recettes': 2,
    'nb_abonnes': 1,
    'nb_abonnements': 0,
  }
  ..recipes = [
    fakeRecipeRow('r1', 'Gratin de chou'),
    fakeRecipeRow('r2', 'Soupe de lentilles', day: 2),
  ];

/// Ouvre la page ; les autres pages sont remplacées par leur adresse.
Future<void> _open(WidgetTester tester, FakeAccount account, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await account.signIn(tester);
  await tester.pumpWidget(MaterialApp(
    home: const ProfilePage(),
    onGenerateRoute: (settings) => MaterialPageRoute(
      builder: (_) => Scaffold(
          body: Text('page ${settings.name} ${settings.arguments ?? ''}')),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Touche [finder], après avoir fait défiler la page jusqu'à lui.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Partie de [finder] vraiment dessinée, une fois appliquées les coupes des
/// zones qui la contiennent.
Rect _visiblePart(WidgetTester tester, Finder finder) {
  var visible = tester.getRect(finder);
  RenderObject child = tester.renderObject(finder);
  for (var parent = child.parent; parent != null; parent = child.parent) {
    final clip = parent.describeApproximatePaintClip(child);
    if (clip != null) {
      visible = visible.intersect(
          MatrixUtils.transformRect(parent.getTransformTo(null), clip));
    }
    child = parent;
  }
  return visible;
}

void main() {
  for (final (device, size) in _devices) {
    final phone = size == _phone;

    group('sur $device', () {
      testWidgets('toutes les parties, dans l ordre', (tester) async {
        await _open(tester, _fullAccount(), size);

        double top(String text) => tester.getTopLeft(find.text(text)).dy;
        void inOrder(List<String> texts) {
          for (var i = 1; i < texts.length; i++) {
            expect(top(texts[i]), greaterThan(top(texts[i - 1])),
                reason: '« ${texts[i]} » sous « ${texts[i - 1]} »');
          }
        }

        inOrder(['Camille Martin', '@camille', 'Mes recettes', 'Mes dossiers']);
        inOrder([
          'Mes préférences',
          'Régime',
          'Allergènes',
          'Mon objectif',
          'Mes goûts',
          'Déconnexion',
        ]);
        if (phone) {
          inOrder(['Mes dossiers', 'Apéros', 'Mes préférences']);
          expect(find.text('camille@exemple.fr'), findsNothing);
          expect(find.text('2 favoris'), findsNothing);
        } else {
          expect(top('Mes préférences'),
              moreOrLessEquals(top('Mes dossiers'), epsilon: 12),
              reason: 'côte à côte');
          expect(find.text('camille@exemple.fr'), findsOneWidget);
          expect(find.text('2 favoris'), findsOneWidget);
          expect(find.text('2 dossiers'), findsOneWidget);
        }
        expect(find.text('Végétarien'), findsNWidgets(phone ? 1 : 2));
        expect(find.text('Gluten, Fruits à coque'), findsOneWidget);
        expect(find.text('Manger équilibré'), findsOneWidget);
        expect(find.text('Swipe 12 recettes pour des suggestions à ton goût'),
            findsOneWidget);
        expect(find.text('Modifier mes infos'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('profil public : compteurs, bio et liens', (tester) async {
        await _open(tester, _fullAccount(), size);
        expect(
            find.text('2 recettes · 1 abonné · 0 abonnement'), findsOneWidget);
        expect(find.text('Cuisine du marché.'), findsOneWidget);

        await _tap(tester, find.text('Modifier mon profil'));
        expect(find.text('Modifier mon profil public'), findsOneWidget);
        await _tap(tester, find.text('Annuler'));

        await _tap(tester, find.text('Voir mon profil public'));
        expect(find.text('page /user {id: $fakeAccountId}'), findsOneWidget);
      });

      testWidgets('sans pseudo : invitation, et demandé avant de publier',
          (tester) async {
        await _open(tester, _fullAccount()..publicProfile = null, size);
        expect(find.text('Ton profil public'), findsOneWidget);
        await _tap(tester, find.text('Choisir mon pseudo'));
        expect(find.text('Créer mon profil public'), findsOneWidget);
        await _tap(tester, find.text('Annuler'));

        await _tap(tester, find.text('Publier'));
        expect(
            find.text('Tes recettes seront signées de ton pseudo : '
                'choisis-le avant de publier.'),
            findsOneWidget);
      });

      testWidgets('profil public illisible : le message remplace la carte',
          (tester) async {
        await _open(
            tester, _fullAccount()..publicProfileReadable = false, size);
        expect(find.text('Profil indisponible : vérifie ta connexion.'),
            findsOneWidget);
        expect(find.text('Choisir mon pseudo'), findsNothing);
        expect(find.text('Mes dossiers'), findsOneWidget);
      });

      testWidgets('profil public illisible : « Réessayer » le relit',
          (tester) async {
        final account = _fullAccount()..publicProfileReadable = false;
        await _open(tester, account, size);
        await _tap(tester, find.text('Réessayer'));
        expect(find.text('Profil indisponible : vérifie ta connexion.'),
            findsOneWidget,
            reason: 'toujours en panne');

        account.publicProfileReadable = true;
        await _tap(tester, find.text('Réessayer'));
        expect(find.text('@camille'), findsOneWidget);
        expect(find.text('Réessayer'), findsNothing);
      });

      testWidgets('mes recettes : publier, ouvrir', (tester) async {
        final account = _fullAccount();
        await _open(tester, account, size);
        // La plus récente d'abord.
        expect(tester.getTopLeft(find.text('Soupe de lentilles')).dx,
            lessThan(tester.getTopLeft(find.text('Gratin de chou')).dx));

        await _tap(tester, find.text('Publier'));
        expect(find.text('page /publish '), findsOneWidget);
        // Une recette publiée vide ce cache.
        account.recipes.add(fakeRecipeRow('r3', 'Tarte aux poires', day: 3));
        EcoDietApi().invalidateCatalogCache();
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
        expect(find.text('Tarte aux poires'), findsOneWidget,
            reason: 'liste relue au retour');

        await _tap(tester, find.text('Soupe de lentilles'));
        expect(find.text('page /recipe {id: r2}'), findsOneWidget);
      });

      testWidgets('mes recettes défilées : rien ne dépasse de la partie',
          (tester) async {
        await _open(
            tester,
            _fullAccount()
              ..recipes = [
                for (var i = 0; i < 12; i++) fakeRecipeRow('r$i', 'Recette $i'),
              ],
            size);
        // La corbeille de la deuxième carte se retrouve à cheval sur le bord.
        tester
            .state<ScrollableState>(find.descendant(
                of: find.byType(MyRecipesSection),
                matching: find.byType(Scrollable)))
            .position
            .jumpTo(350);
        await tester.pumpAndSettle();

        // Au-delà, un bouton dessiné ne répondrait pas.
        final section = tester.getRect(find.byType(MyRecipesSection));
        final buttons = find.byTooltip('Supprimer');
        for (var i = 0; i < buttons.evaluate().length; i++) {
          final visible = _visiblePart(tester, buttons.at(i));
          if (visible.width <= 0) continue;
          expect(visible.left, greaterThanOrEqualTo(section.left));
          expect(visible.right, lessThanOrEqualTo(section.right));
        }
        if (phone) {
          expect(section.width, size.width,
              reason: 'les cartes défilent jusqu au bord de l écran');
        }
      });

      testWidgets('supprimer une recette : confirmation, puis message',
          (tester) async {
        final account = _fullAccount();
        await _open(tester, account, size);

        await _tap(tester, find.byTooltip('Supprimer').first);
        expect(find.text('Supprimer cette recette\u00a0?'), findsOneWidget);
        expect(
            find.text('« Soupe de lentilles » et sa photo seront supprimées '
                "pour tout le monde. C'est définitif."),
            findsOneWidget);
        await _tap(tester, find.text('Annuler'));
        expect(account.writes, isEmpty);

        await _tap(tester, find.byTooltip('Supprimer').first);
        await _tap(tester, find.text('Supprimer'));
        expect(
            account.writes, ['POST supprimer_recette {"p_recette_id":"r2"}']);
        expect(find.text('Recette supprimée.'), findsOneWidget);
        expect(find.text('Soupe de lentilles'), findsNothing);
        expect(find.text('Gratin de chou'), findsOneWidget);
      });

      testWidgets('suppression refusée : le message de la base, recette gardée',
          (tester) async {
        await _open(tester,
            _fullAccount()..deleteRefusal = 'Recette introuvable.', size);
        await _tap(tester, find.byTooltip('Supprimer').first);
        await _tap(tester, find.text('Supprimer'));
        expect(find.text('Recette introuvable.'), findsOneWidget);
        expect(find.text('Soupe de lentilles'), findsOneWidget);
      });

      testWidgets('compte vide : chaque partie dit quoi faire', (tester) async {
        await _open(
            tester,
            FakeAccount()
              ..user = {'prenom': '', 'nom': ''}
              ..recipes = [],
            size);
        expect(find.text('camille'), findsOneWidget,
            reason: 'sans nom, le début de l\'e-mail');
        expect(find.text('Tu n\'as encore publié aucune recette.'),
            findsOneWidget);
        expect(find.textContaining('Aucun dossier pour l\'instant'),
            findsOneWidget);
        expect(
            find.textContaining(phone
                ? 'Touche + pour en créer un'
                : 'Crée-en un avec « Nouveau dossier »'),
            findsOneWidget);
        expect(
            find.text(
                'Choisis-le : chaque recette te dira si elle te convient'),
            findsOneWidget);
        expect(find.text('Régime'), findsNothing);
        expect(find.text('Allergènes'), findsNothing);
        expect(find.text('Mon objectif'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('préférences illisibles : dit, sans régime ni allergènes',
          (tester) async {
        await _open(tester, _fullAccount()..preferencesReadable = false, size);
        // Ordinateur : aussi dans la pastille du haut.
        expect(
            find.descendant(
                of: find.byType(PreferencesSection),
                matching: find.text(preferencesUnavailableMessage)),
            findsOneWidget);
        expect(find.text('Régime'), findsNothing);
        expect(find.text('Allergènes'), findsNothing);
        expect(find.text('Apéros'), findsOneWidget);
      });

      testWidgets('supprimer un dossier : confirmation avec son nom',
          (tester) async {
        final account = _fullAccount();
        await _open(tester, account..recipes = [], size);
        await _tap(tester, find.byIcon(Icons.more_horiz).first);
        await _tap(tester, find.text('Supprimer'));
        expect(
            find.text('Veux-tu supprimer le dossier "Apéros" ? '
                'Cette action est irréversible.'),
            findsOneWidget);
        await _tap(tester, find.text('Annuler'));
        expect(account.writes, isEmpty);
        expect(find.text('Apéros'), findsOneWidget);
      });

      testWidgets('modifier un dossier : sa couleur actuelle est cochée',
          (tester) async {
        final semantics = tester.ensureSemantics();
        await _open(tester, _fullAccount()..recipes = [], size);
        await _tap(tester, find.byIcon(Icons.more_horiz).first);
        await _tap(tester, find.text('Modifier'));
        expect(find.text('Modifier le dossier'), findsOneWidget);
        expect(find.bySemanticsLabel('Orange, sélectionné'), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp(', sélectionné')), findsOneWidget);
        semantics.dispose();
      });

      testWidgets('toucher un dossier l ouvre', (tester) async {
        await _open(tester, _fullAccount(), size);
        await _tap(tester, find.text('Batch cooking'));
        expect(find.textContaining('page /folder {id: 2, label: Batch cooking'),
            findsOneWidget);
      });

      testWidgets('mon objectif : choix, enregistrement et message',
          (tester) async {
        final account = _fullAccount();
        await _open(tester, account, size);
        await _tap(tester, find.text('Mon objectif'));
        expect(
            find.text('Chaque recette te dira si elle convient à cet objectif. '
                "C'est une indication, pas un conseil médical."),
            findsOneWidget);
        await _tap(tester, find.text('Annuler'));
        expect(account.writes, isEmpty);

        await _tap(tester, find.text('Mon objectif'));
        await _tap(tester, find.text('Prendre de la masse'));
        expect(
            account.writes, ['PATCH utilisateurs {"objectif":"gain_muscle"}']);
        expect(currentGoal.value, UserGoal.gainMuscle);
        expect(find.text('Objectif enregistré : prendre de la masse.'),
            findsOneWidget);
        expect(find.text('Prendre de la masse'), findsOneWidget);
      });

      testWidgets('textes longs : rien ne déborde', (tester) async {
        final account = _fullAccount();
        account.user = {
          ...account.user,
          'prenom': 'Marie-Charlotte Alexandrine',
          'nom': 'de la Villardière-Montgomery',
          'allergies': [
            'gluten', 'lactose', 'nuts', 'peanuts', 'eggs', 'soy', //
          ],
        };
        account.publicProfile = {
          ...account.publicProfile!,
          'pseudo': 'marie_charlotte.villardiere_30',
          'bio': 'Une bio vraiment très longue, écrite sans reprendre son '
                  'souffle. ' *
              4,
          'nb_recettes': 1234,
          'nb_abonnes': 56789,
          'nb_abonnements': 1011,
        };
        account.state['folders'] = [
          fakeFolder(1, 'Recettes du dimanche soir quand il pleut', 0xFF2196F3),
          fakeFolder(2, 'Anticonstitutionnellementvôtre', 0xFF2196F3),
        ];
        account.recipes = [
          fakeRecipeRow('r1',
              'Gratin de chou romanesco aux noisettes et à la crème de coco'),
        ];
        await _open(tester, account, size);
        expect(find.textContaining('Marie-Charlotte'), findsOneWidget);
        expect(find.textContaining('Recettes du dimanche'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('menu d un dossier renommé entre-temps : le nom à jour',
      (tester) async {
    final edited = <String>[];
    Widget section(String label) => MaterialApp(
          home: Scaffold(
            body: FoldersSection(
              folders: [UserFolder.fromMap(fakeFolder(1, label, 0xFF2196F3))],
              onCreate: () {},
              onOpen: (_) {},
              onEdit: (folder) => edited.add(folder.label),
              onDelete: (_) {},
            ),
          ),
        );
    await tester.pumpWidget(section('Rapides'));
    await _tap(tester, find.byIcon(Icons.more_horiz));
    await tester.pumpWidget(section('Express'));
    await _tap(tester, find.text('Modifier'));
    expect(edited, ['Express']);
  });

  testWidgets('beaucoup de recettes : seules les cartes visibles sont créées',
      (tester) async {
    await _open(
        tester,
        _fullAccount()
          ..recipes = [
            for (var i = 0; i < 300; i++) fakeRecipeRow('r$i', 'Recette $i'),
          ],
        _computer);
    expect(find.byTooltip('Supprimer').evaluate().length, lessThan(20));
  });

  for (final (name, size, scale) in [
    ('petit téléphone', const Size(320, 700), 1.0),
    ('téléphone, texte agrandi', const Size(390, 800), 2.0),
    ('fenêtre étroite', const Size(690, 900), 1.0),
    ('petite fenêtre d ordinateur', const Size(800, 900), 1.0),
    ('ordinateur, texte agrandi', const Size(1000, 900), 1.5),
  ]) {
    testWidgets('$name : rien ne déborde', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _open(tester, _fullAccount(), size);
      expect(tester.takeException(), isNull);
    });
  }
}
