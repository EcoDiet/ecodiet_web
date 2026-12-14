import 'dart:async';

import 'package:eco_diet_v0/pages/recipe_infos/recipe_infos_controller.dart';
import 'package:eco_diet_v0/pages/recipe_infos/recipe_infos_page.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/favorites_service.dart';
import 'package:eco_diet_v0/utils/text_labels.dart' show notSavedMessage;
import 'package:eco_diet_v0/widgets/recipe/recipe_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../helpers/fake_recipe_api.dart';
import '../helpers/screen.dart';

// La fiche recette entière : parties, ordre, textes et actions. Les avis et
// l'objectif sont dans `recipe_infos_account_test.dart`.

const _phone = Size(390, 844);
const _computer = Size(1280, 800);
const _devices = [('téléphone', _phone), ('ordinateur', _computer)];

Widget _page(EcoDietApi api, {String? type = 'dessert'}) => RecipeInfosPage(
    controller:
        RecipeInfosController(recipeId: 'r1', fallbackType: type, api: api));

/// Ouvre la fiche par-dessus une autre page, comme dans l'app.
Future<void> _open(WidgetTester tester, EcoDietApi api, Size size,
    {double textScale = 1, String? type = 'dessert'}) async {
  setScreenSize(tester, size);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  FavoritesService().clear();
  addTearDown(FavoritesService().clear);
  await tester.pumpWidget(MaterialApp(
    // La police de l'app : celle des tests, très large, fausse les mesures.
    theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
    home: const Scaffold(body: Text('page d avant')),
    onGenerateRoute: (settings) => MaterialPageRoute<void>(
      builder: (_) => settings.name == '/recipe'
          ? _page(api, type: type)
          : Scaffold(body: Text('page ${settings.name} ${settings.arguments}')),
    ),
  ));
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .pushNamed<void>('/recipe');
  await tester.pumpAndSettle();
}

/// Tous les textes affichés, dans l'ordre de la page.
List<String> _texts(WidgetTester tester) => [
      for (final text in tester.widgetList<RichText>(find.byType(RichText)))
        text.text.toPlainText(),
    ];

/// Allergènes écrits dans les pastilles de la fiche, dans l'ordre.
List<String> _shownAllergens(WidgetTester tester) => [
      for (final text in _texts(tester))
        if (text.startsWith('Allergène: ')) text.substring(11),
    ];

Finder _pill(String text) => find
    .byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == text);

void main() {
  for (final (device, size) in _devices) {
    final phone = size == _phone;

    group('fiche recette, $device', () {
      testWidgets('toutes les parties, dans l ordre', (tester) async {
        await _open(
            tester,
            FakeRecipeApi(
                recipe: fakeRecipe(authorId: 'lea', authorPseudo: 'lea')),
            size);
        double top(String text) => tester.getTopLeft(_pill(text).first).dy;
        void inOrder(List<String> texts) {
          for (var i = 1; i < texts.length; i++) {
            expect(top(texts[i]), greaterThan(top(texts[i - 1])),
                reason: '« ${texts[i]} » sous « ${texts[i - 1]} »');
          }
        }

        const scores = [
          'Nouilles sautées',
          'par @lea',
          'Plat principal',
          'Impact carbone',
          'Score santé',
          'Vitamines et minéraux',
        ];
        const content = [
          'Allergène: Gluten',
          'Ingrédients',
          '200 g de nouilles',
          '2 carottes',
          '1,5 cuillère d\'huile d\'olive',
          'Équipements',
          'wok',
          'couteau',
          'Étapes',
          'Cuire les nouilles',
          'Ajouter les légumes',
        ];
        if (phone) {
          inOrder([...scores, ...content, 'Ajouter aux favoris']);
        } else {
          inOrder([...scores, 'Ajouter aux favoris']);
          inOrder(content);
          expect(tester.getTopLeft(find.text('Ingrédients')).dx,
              lessThan(tester.getTopLeft(find.text('Impact carbone')).dx),
              reason: 'la recette à gauche, les scores à droite');
        }
        // Sans photo : la feuille.
        expect(
            tester.widget<RecipePhoto>(find.byType(RecipePhoto)).leafSize, 72);
        // Temps, difficulté ; nombre d'ingrédients et numéros des étapes.
        for (final text in ['Temps', '1h 15min', 'Difficulté', 'Difficile']) {
          expect(find.text(text), findsOneWidget, reason: text);
        }
        expect(find.text('3'), findsOneWidget);
        expect(find.text('1'), findsOneWidget);
        // Pastilles sur une ligne, dans l'ordre.
        expect(_texts(tester).where((t) => t.contains(': ')), [
          'Allergène: Gluten',
          'Allergène: Fruits à coque',
          'Type: Plat principal',
          'Régime: Végétarien',
          'Occasion: Noël',
        ]);
        expect(find.text('Ajouter à un dossier'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('parties vides : pas de titre seul', (tester) async {
        await _open(
            tester,
            FakeRecipeApi(
                recipe: fakeRecipe(
              allergens: [],
              ingredients: [],
              utensils: [],
              steps: '',
              occasions: [],
              diet: null,
              dishType: null,
            )),
            size);
        for (final title in ['Ingrédients', 'Équipements', 'Étapes']) {
          expect(find.text(title), findsNothing, reason: title);
        }
        expect(_texts(tester).where((t) => t.contains(': ')), isEmpty);
        expect(find.text('Estimation indisponible'), findsNWidgets(3));
        expect(tester.takeException(), isNull);
      });

      testWidgets('montre tous les allergènes', (tester) async {
        await _open(
            tester,
            FakeRecipeApi(
                recipe: fakeRecipe(
                    allergens: ['gluten', 'fruits_a_coque', 'oeuf'])),
            size);
        expect(_shownAllergens(tester), ['Gluten', 'Fruits à coque', 'Œuf']);
      });

      testWidgets('ne répète pas un allergène, ignore un libellé vide',
          (tester) async {
        await _open(
            tester,
            FakeRecipeApi(
                recipe: fakeRecipe(allergens: [
              'fruits_a_coque', ' ', 'Fruits a coque', 'soja', //
            ])),
            size);
        expect(_shownAllergens(tester), ['Fruits à coque', 'Soja']);
      });

      testWidgets('sans allergène : aucune pastille « Allergène »',
          (tester) async {
        await _open(
            tester, FakeRecipeApi(recipe: fakeRecipe(allergens: [])), size);
        expect(_shownAllergens(tester), isEmpty);
        expect(_texts(tester).where((t) => t.contains(': ')), hasLength(3));
      });

      testWidgets('retour : la page d avant', (tester) async {
        await _open(tester, FakeRecipeApi(recipe: fakeRecipe()), size);
        await tester.tap(phone
            ? find.byIcon(Icons.arrow_back_ios_new_rounded)
            : find.text('Retour'));
        await tester.pumpAndSettle();
        expect(find.text('page d avant'), findsOneWidget);
      });

      testWidgets('favori : ajouté, puis retiré', (tester) async {
        final api = FakeRecipeApi(recipe: fakeRecipe());
        await _open(tester, api, size);
        await tapAndSettle(tester, find.text('Ajouter aux favoris'));
        expect(find.text('Retirer des favoris'), findsOneWidget);
        await tapAndSettle(tester, find.text('Retirer des favoris'));
        expect(find.text('Ajouter aux favoris'), findsOneWidget);
        expect(api.calls, ['fav r1', 'unfav r1']);
        expect(find.text(notSavedMessage), findsNothing);
      });

      testWidgets('déjà en favori à l ouverture ; suit les autres pages',
          (tester) async {
        final api = FakeRecipeApi(recipe: fakeRecipe())..favorites = {'r1'};
        await _open(tester, api, size);
        expect(find.text('Retirer des favoris'), findsOneWidget);
        FavoritesService().replaceAll({});
        await tester.pump();
        expect(find.text('Ajouter aux favoris'), findsOneWidget);
      });

      testWidgets('favori refusé par le serveur : message, état d avant',
          (tester) async {
        await _open(
            tester, FakeRecipeApi(recipe: fakeRecipe())..saves = false, size);
        await tapAndSettle(tester, find.text('Ajouter aux favoris'));
        expect(find.text(notSavedMessage), findsOneWidget);
        expect(find.text('Ajouter aux favoris'), findsOneWidget);
      });

      testWidgets('favori refusé après « Retour » : le message s affiche aussi',
          (tester) async {
        final api = FakeRecipeApi(recipe: fakeRecipe())
          ..saves = false
          ..hold = Completer();
        await _open(tester, api, size);
        await tapAndSettle(tester, find.text('Ajouter aux favoris'));
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
        api.hold!.complete();
        await tester.pumpAndSettle();
        expect(find.text('page d avant'), findsOneWidget);
        expect(find.text(notSavedMessage), findsOneWidget);
      });

      testWidgets('favori sans compte : invite à se connecter', (tester) async {
        final api = FakeRecipeApi(recipe: fakeRecipe(), isLoggedIn: false);
        await _open(tester, api, size);
        await tapAndSettle(tester, find.text('Ajouter aux favoris'));
        expect(find.text('Connecte-toi pour enregistrer tes favoris.'),
            findsOneWidget);
        expect(api.calls, isEmpty);
        expect(find.text('Ajouter aux favoris'), findsOneWidget);
      });

      testWidgets('ajouter à un dossier : la liste, puis la confirmation',
          (tester) async {
        final api = FakeRecipeApi(recipe: fakeRecipe())
          ..addFolder(1, 'Apéros')
          ..addFolder(2, 'Rapides');
        await _open(tester, api, size);
        await tapAndSettle(tester, find.text('Ajouter à un dossier'));
        expect(find.text('Apéros'), findsOneWidget);
        expect(find.text('Nouveau dossier'), findsOneWidget);
        await tapAndSettle(tester, find.text('Rapides'));
        expect(api.calls, ['add r1 to 2']);
        expect(find.text('Ajouté à "Rapides"'), findsOneWidget);
        expect(find.text('Apéros'), findsNothing, reason: 'liste refermée');
      });

      testWidgets('ajout à un dossier refusé : message', (tester) async {
        final api = FakeRecipeApi(recipe: fakeRecipe())
          ..addFolder(1, 'Apéros')
          ..saves = false;
        await _open(tester, api, size);
        await tapAndSettle(tester, find.text('Ajouter à un dossier'));
        await tapAndSettle(tester, find.text('Apéros'));
        expect(find.text('Erreur lors de l\'ajout'), findsOneWidget);
      });

      testWidgets('créer un dossier : la recette y entre', (tester) async {
        final api = FakeRecipeApi(recipe: fakeRecipe());
        await _open(tester, api, size);
        await tapAndSettle(tester, find.text('Ajouter à un dossier'));
        expect(find.text('Aucun dossier créé'), findsOneWidget);
        await tapAndSettle(tester, find.text('Nouveau dossier'));
        expect(find.text('Nom du dossier'), findsWidgets);
        expect(find.text('Couleur du dossier'), findsOneWidget);

        // Sans nom : rien ne part, la fenêtre reste ouverte.
        await tester.enterText(find.byType(TextField).last, '  ');
        await tapAndSettle(tester, find.text('Créer'));
        expect(api.calls, isEmpty);

        await tester.enterText(find.byType(TextField).last, ' Apéros ');
        await tapAndSettle(tester, find.text('Créer'));
        expect(api.calls, ['create Apéros ff2196f3', 'add r1 to 1']);
        expect(find.text('Couleur du dossier'), findsNothing);

        await tapAndSettle(tester, find.text('Ajouter à un dossier'));
        expect(find.text('Apéros'), findsOneWidget);
      });

      testWidgets('créer un dossier : annuler', (tester) async {
        final api = FakeRecipeApi(recipe: fakeRecipe());
        await _open(tester, api, size);
        await tapAndSettle(tester, find.text('Ajouter à un dossier'));
        await tapAndSettle(tester, find.text('Nouveau dossier'));
        await tapAndSettle(tester, find.text('Annuler'));
        expect(api.calls, isEmpty);
        expect(find.text('Couleur du dossier'), findsNothing);
      });

      testWidgets('recette non chargée : le dit, et « Réessayer »',
          (tester) async {
        final api = FakeRecipeApi();
        await _open(tester, api, size);
        expect(find.text('Recette indisponible'), findsOneWidget);
        // Rien qui ressemble à une vraie recette, surtout sans allergène.
        for (final text in ['0 min', 'Facile', 'Ajouter aux favoris']) {
          expect(find.text(text), findsNothing, reason: text);
        }

        await tapAndSettle(tester, find.text('Réessayer'));
        expect(api.reads, 2);
        expect(find.text('Recette indisponible'), findsOneWidget);

        api.recipe = fakeRecipe();
        await tapAndSettle(tester, find.text('Réessayer'));
        expect(find.text('Recette indisponible'), findsNothing);
        expect(find.text('Nouilles sautées'), findsWidgets);
        expect(_shownAllergens(tester), ['Gluten', 'Fruits à coque']);
      });

      testWidgets('recette non chargée : on peut revenir', (tester) async {
        await _open(tester, FakeRecipeApi(), size);
        await tapAndSettle(tester, find.text('Retour'));
        expect(find.text('page d avant'), findsOneWidget);
      });

      testWidgets('dossiers illisibles : la fiche s affiche quand même',
          (tester) async {
        await _open(tester,
            FakeRecipeApi(recipe: fakeRecipe())..failFolders = true, size);
        expect(find.text('Nouilles sautées'), findsWidgets);
      });

      testWidgets('création de dossier refusée : message, saisie gardée',
          (tester) async {
        final api = FakeRecipeApi(recipe: fakeRecipe())..saves = false;
        await _open(tester, api, size);
        await tapAndSettle(tester, find.text('Ajouter à un dossier'));
        await tapAndSettle(tester, find.text('Nouveau dossier'));
        await tester.enterText(find.byType(TextField).last, 'Apéros');
        await tapAndSettle(tester, find.text('Créer'));
        expect(find.text(notSavedMessage), findsOneWidget);
        expect(find.text('Couleur du dossier'), findsOneWidget);
        expect(find.text('Apéros'), findsOneWidget);
        expect(api.calls, ['create Apéros ff2196f3']);

        api.saves = true;
        await tapAndSettle(tester, find.text('Créer'));
        expect(find.text('Couleur du dossier'), findsNothing);
        expect(api.calls.last, 'add r1 to 1');
      });

      testWidgets('créer un dossier sans compte : invite à se connecter',
          (tester) async {
        await _open(tester,
            FakeRecipeApi(recipe: fakeRecipe(), isLoggedIn: false), size);
        await tapAndSettle(tester, find.text('Ajouter à un dossier'));
        await tapAndSettle(tester, find.text('Nouveau dossier'));
        await tester.enterText(find.byType(TextField).last, 'Apéros');
        await tapAndSettle(tester, find.text('Créer'));
        expect(
            find.text('Connecte-toi pour créer un dossier.'), findsOneWidget);
        expect(find.text('Apéros'), findsOneWidget);
      });

      testWidgets('dossier créé, mais recette pas ajoutée : le dit',
          (tester) async {
        final api = FakeRecipeApi(recipe: fakeRecipe())..addsToFolder = false;
        await _open(tester, api, size);
        await tapAndSettle(tester, find.text('Ajouter à un dossier'));
        await tapAndSettle(tester, find.text('Nouveau dossier'));
        await tester.enterText(find.byType(TextField).last, 'Apéros');
        await tapAndSettle(tester, find.text('Créer'));
        expect(find.text('Couleur du dossier'), findsNothing);
        expect(find.text('Erreur lors de l\'ajout'), findsOneWidget);
      });

      testWidgets('beaucoup de dossiers, grand texte : la liste défile',
          (tester) async {
        final api = FakeRecipeApi(recipe: fakeRecipe());
        for (var i = 1; i <= 30; i++) {
          api.addFolder(i, 'Dossier $i');
        }
        await _open(tester, api, size);
        await tapAndSettle(tester, find.text('Ajouter à un dossier'));
        expect(tester.takeException(), isNull);
        await tapAndSettle(tester, find.text('Dossier 30'));
        expect(api.calls, ['add r1 to 30']);
      });

      testWidgets('textes longs et agrandis : rien ne déborde', (tester) async {
        const long = 'Porc au curry et lait de coco, riz basmati parfumé à la '
            'cardamome et coriandre fraîche du jardin';
        for (final width in [320.0, 390.0, 800.0, 1280.0]) {
          for (final scale in [1.0, 1.5, 2.0]) {
            await _open(
                tester,
                FakeRecipeApi(
                    recipe: fakeRecipe(
                  title: long,
                  ingredients: ['2 cuillères à soupe de pâte de curry $long'],
                  authorId: 'lea',
                  authorPseudo: 'marie.claire.des.champs.et.des.bois',
                )),
                Size(width, size.height),
                textScale: scale);
            expect(tester.takeException(), isNull, reason: '$width × $scale');
          }
        }
      });

      testWidgets('auteur : ouvre son profil', (tester) async {
        await _open(
            tester,
            FakeRecipeApi(
                recipe: fakeRecipe(authorId: 'lea', authorPseudo: 'lea')),
            size);
        await tapAndSettle(tester, _pill('par @lea'));
        expect(find.text('page /user {id: lea}'), findsOneWidget);
      });
    });
  }

  testWidgets('ordinateur, ni type ni régime : « Détail de la recette »',
      (tester) async {
    final api = FakeRecipeApi(recipe: fakeRecipe(dishType: null, diet: null));
    await _open(tester, api, _computer, type: null);
    expect(find.text('Détail de la recette'), findsOneWidget);
  });

  testWidgets('ordinateur : aucune pastille ne sort de la colonne de gauche',
      (tester) async {
    await _open(
        tester,
        FakeRecipeApi(
            recipe: fakeRecipe(allergens: [
          'gluten', 'fruits_a_coque', 'oeuf', 'lactose', 'crustaces', 'soja', //
        ])),
        _computer);
    final pills = _texts(tester).where((t) => t.contains(': ')).toList();
    expect(pills, hasLength(9));
    final right = tester.getTopLeft(find.text('Impact carbone')).dx;
    for (final pill in pills) {
      expect(tester.getRect(_pill(pill)).right, lessThan(right), reason: pill);
    }
  });

  testWidgets('téléphone : les pastilles défilent de côté, sur une ligne',
      (tester) async {
    await _open(tester, FakeRecipeApi(recipe: fakeRecipe()), _phone);
    final first = _pill('Allergène: Gluten');
    final last = _pill('Occasion: Noël');
    await tester.ensureVisible(first);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(last).dy, tester.getTopLeft(first).dy);
    expect(tester.getTopLeft(last).dx, greaterThan(_phone.width));
    await tester.drag(first, const Offset(-1500, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopRight(last).dx, lessThan(_phone.width));
  });
}
