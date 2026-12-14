import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:eco_diet_v0/models/public_profile.dart';
import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/models/recipe_draft.dart';
import 'package:eco_diet_v0/pages/publish_recipe/publish_footer.dart';
import 'package:eco_diet_v0/pages/publish_recipe/publish_recipe_controller.dart';
import 'package:eco_diet_v0/pages/publish_recipe/publish_recipe_page.dart';
import 'package:eco_diet_v0/pages/publish_recipe/publish_recipe_widgets.dart';
import 'package:eco_diet_v0/rules/carbon_calculator.dart';
import 'package:eco_diet_v0/rules/nutrition_calculator.dart';
import 'package:eco_diet_v0/rules/season_calendar.dart';
import 'package:eco_diet_v0/services/recipe_publisher.dart';
import 'package:eco_diet_v0/services/social_service.dart';
import 'package:eco_diet_v0/widgets/choice_widgets.dart';
import 'package:eco_diet_v0/widgets/recipe/carbon_badge.dart';
import 'package:eco_diet_v0/widgets/recipe/health_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../helpers/fake_publish_api.dart';
import '../helpers/screen.dart';

/// Faux envoi : chaque envoi attend sa propre réponse.
class _Publisher implements RecipePublisher {
  final drafts = <RecipeDraft>[];

  /// Réponses du serveur, dans l'ordre des envois.
  final answers = <Completer<String>>[];

  @override
  Future<String> publish(RecipeDraft draft) {
    drafts.add(draft);
    answers.add(Completer<String>());
    return answers.last.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Image lue à la place de celle que la personne choisirait.
const _photoPath = 'assets/logo/EcoDiet-Logo.png';

/// Le sélecteur de photo du téléphone ou de l'ordinateur répond [path]
/// (`null` : choix annulé).
void _mockPicker(WidgetTester tester, String? path) {
  const channel = MethodChannel('plugins.flutter.io/image_picker');
  tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (_) async => path);
  addTearDown(() => tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));
}

/// Touche l'emplacement de la photo et attend la lecture du fichier.
Future<void> _pickPhoto(WidgetTester tester, String? path) async {
  _mockPicker(tester, path);
  final add = find.text('Ajouter une photo');
  await tester.runAsync(() async {
    await tester.tap(add.evaluate().isEmpty ? find.text('Changer') : add);
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await tester.pump();
}

RecipePreview _preview(List<String> ingredients) => RecipePreview(
    recipeId: 'r',
    title: 'Recette',
    photo: '',
    durationMinutes: 20,
    dishTypeLabel: 'dessert',
    ingredients: ingredients);

Widget _page(FakePublishApi api) {
  final controller = PublishRecipeController(api: api);
  addTearDown(controller.dispose);
  return PublishRecipePage(controller: controller);
}

/// Message de réussite, avec l'espace insécable d'avant le « ! ».
const _published = 'Recette publiée\u00A0!';

/// Taille où tout le formulaire tient sans défiler, sur deux colonnes.
const _tall = Size(1300, 2400);

Future<void> _pump(WidgetTester tester, Size size,
    {FakePublishApi? api}) async {
  setScreenSize(tester, size);
  await tester.pumpWidget(MaterialApp(home: _page(api ?? FakePublishApi())));
  await tester.pumpAndSettle();
}

/// Formulaire ouvert depuis une autre page, avec la fiche recette comme
/// destination : renvoie ce que la fiche a reçu.
Future<List<Object?>> _pumpInApp(
    WidgetTester tester, FakePublishApi api) async {
  setScreenSize(tester, _tall);
  final opened = <Object?>[];
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.push(
              context, MaterialPageRoute<void>(builder: (_) => _page(api))),
          child: const Text('Accueil'),
        ),
      ),
    ),
    routes: {
      '/recipe': (context) {
        opened.add(ModalRoute.of(context)!.settings.arguments);
        return const Scaffold(body: Text('Fiche recette'));
      },
    },
  ));
  await tester.tap(find.text('Accueil'));
  await tester.pumpAndSettle();
  return opened;
}

/// Remplit tout ce qui est obligatoire.
Future<void> _fillAll(WidgetTester tester) async {
  await _pickPhoto(tester, _photoPath);
  await tester.enterText(
      _field('Ex. Curry de lentilles corail'), '  Curry de lentilles ');
  await tester.enterText(_field('Ex. 30'), '25');
  await tester.tap(find.text('Plat principal'));
  await tester.tap(find.text('Végan'));
  await tester.enterText(_field('Qté'), '200');
  await tester.enterText(_field('Ingrédient (ex. tomate)'), 'lentilles');
  await tester.enterText(_field('Ex. Rincer les lentilles, puis…'), 'Cuire. ');
  await tester.pump();
}

bool _enabled(WidgetTester tester, String tooltip, {int at = 0}) =>
    tester
        .widget<IconButton>(find
            .ancestor(
                of: find.byTooltip(tooltip).at(at),
                matching: find.byType(IconButton))
            .first)
        .onPressed !=
    null;

/// Contenu des champs portant cet exemple grisé, de haut en bas.
List<String> _texts(WidgetTester tester, String hint) => [
      for (final field in tester.widgetList<TextField>(_field(hint)))
        field.controller!.text,
    ];

/// Les vrais fichiers de l'app, pour des scores calculés comme en ligne.
void _useRealScores() {
  Map<String, dynamic> read(String name) =>
      jsonDecode(File('assets/data/$name.json').readAsStringSync())
          as Map<String, dynamic>;
  CarbonCalculator.instance = CarbonCalculator.fromJson(read('carbone'));
  SeasonCalendar.instance = SeasonCalendar.fromJson(read('saison'));
  NutritionCalculator.instance =
      NutritionCalculator.fromJson(read('nutrition'));
  addTearDown(() {
    CarbonCalculator.instance = CarbonCalculator.empty();
    SeasonCalendar.instance = SeasonCalendar.empty();
    NutritionCalculator.instance = NutritionCalculator.empty();
  });
}

Finder _field(String hint) => find.widgetWithText(TextField, hint);

void main() {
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
    await tester.enterText(_field('Ex. 30'), '30');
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

  for (final (device, size) in [
    ('petit téléphone', const Size(320, 640)),
    ('ordinateur', const Size(1000, 800)),
  ]) {
    testWidgets('texte doublé et erreur affichée, $device : rien ne déborde',
        (tester) async {
      _useRealScores();
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      setScreenSize(tester, Size(size.width, 9000));
      await tester.pumpWidget(MaterialApp(
        // La police de l'app : celle des tests, très large, fausse les mesures.
        theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
        home: _page(FakePublishApi()),
      ));
      await tester.pumpAndSettle();
      await _pickPhoto(tester, 'fichier/absent.jpg');
      await tester.enterText(
          _field('Ingrédient (ex. tomate)'), 'lentilles corail du Puy bio');
      await tester.enterText(_field('Qté'), '1250,5');
      await tester.tap(find.text('Publier'));
      await tester.pumpAndSettle();
      expect(find.text('Impossible d\'ouvrir cette photo.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('petit téléphone, texte doublé : l\'envoi en cours tient en bas',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    setScreenSize(tester, const Size(320, 640));
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
      home: Scaffold(
        body: PublishFooter(
          horizontalPadding: 16,
          missing: const [],
          tried: false,
          isSending: true,
          error: null,
          onPublish: () {},
        ),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Publication…'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('« Durée » et « Portions » : même hauteur, texte agrandi',
      (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    setScreenSize(tester, _tall);
    await tester.pumpWidget(MaterialApp(
      // Ordinateur : là où Material resserre les champs.
      theme: ThemeData(
          platform: TargetPlatform.macOS,
          visualDensity: VisualDensity.compact,
          textTheme: GoogleFonts.interTextTheme()),
      home: _page(FakePublishApi()),
    ));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(PortionsStepper)).height,
        tester.getSize(_field('Ex. 30')).height);
  });

  testWidgets('clavier : la photo, puis le titre, puis la durée',
      (tester) async {
    await _pump(tester, _tall);
    await _pickPhoto(tester, _photoPath);
    bool focused(Finder finder) =>
        Focus.of(tester.element(finder), scopeOk: true).hasFocus;
    FocusManager.instance.primaryFocus?.unfocus();
    final order = <String>[];
    for (var i = 0; i < 6; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      if (focused(find.text('Changer'))) order.add('photo');
      for (final (name, hint) in [
        ('titre', 'Ex. Curry de lentilles corail'),
        ('durée', 'Ex. 30'),
      ]) {
        final editable = tester.widget<EditableText>(find.descendant(
            of: _field(hint), matching: find.byType(EditableText)));
        if (editable.focusNode.hasFocus) order.add(name);
      }
    }
    expect(order, ['photo', 'titre', 'durée']);
  });

  testWidgets('lecteurs d\'écran : chaque champ rempli garde son nom',
      (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _tall);
    await _fillAll(tester);
    for (final (name, value) in [
      ('Titre', '  Curry de lentilles '),
      ('Durée totale', '25'),
      ('Portions', '4'),
      ('Quantité', '200'),
      ('Ingrédient', 'lentilles'),
      ('Étape 1', 'Cuire. '),
    ]) {
      final field = find.ancestor(
          of: find.byWidgetPredicate(
              (w) => w is EditableText && w.controller.text == value),
          matching: find.byType(TextField));
      expect(tester.getSemantics(field.first).label, contains(name));
    }
    handle.dispose();
  });

  testWidgets('étapes : les champs restent alignés à partir de la dixième',
      (tester) async {
    await _pump(tester, const Size(1300, 4000));
    for (var i = 0; i < 9; i++) {
      await tester.tap(find.text('Ajouter une étape'));
      await tester.pumpAndSettle();
    }
    expect(tester.getTopLeft(_field('Étape 10')).dx,
        tester.getTopLeft(_field('Étape 2')).dx);
  });

  // ── Ce qui manque ────────────────────────────────────────────────────────

  testWidgets('la phrase du bas suit la saisie, puis « Prête »',
      (tester) async {
    await _pump(tester, _tall);
    await _fillAll(tester);
    expect(find.text('Prête à être publiée'), findsOneWidget);

    // Trois éléments ou moins : tous cités, même avant un essai.
    await tester.enterText(_field('Ex. 30'), '1441');
    await tester.enterText(
        _field('Ex. Curry de lentilles corail'), ' ab '); // trop court
    await tester.pump();
    expect(find.text('Il manque le titre et la durée.'), findsOneWidget);
    await tester.tap(find.text('Plat principal'));
    await tester.pump();
    expect(find.text('Il manque le titre, la durée et le type de plat.'),
        findsOneWidget);
    await tester.tap(find.text('Plat principal'));

    await tester.enterText(_field('Ex. 30'), '1440');
    await tester.enterText(_field('Ex. Curry de lentilles corail'), 'abc');
    await tester.pump();
    expect(find.text('Prête à être publiée'), findsOneWidget);
  });

  testWidgets('après un essai incomplet, la phrase passe en rouge',
      (tester) async {
    await _pump(tester, _tall);
    Color? color(String text) =>
        tester.widget<Text>(find.text(text)).style!.color;
    final before = color('Il manque la photo, le titre et 5 autres éléments.');
    final photoBefore = color('Ajouter une photo');
    await tester.tap(find.text('Publier'));
    await tester.pump();
    final after = color('Il manque la photo, le titre, la durée, le type de '
        'plat, le régime, un ingrédient et une étape.');
    expect(after, isNot(before));
    expect(color('Ajouter une photo'), after);
    expect(photoBefore, isNot(after));
  });

  testWidgets('quantité demandée pour chaque ingrédient qui compte',
      (tester) async {
    _useRealScores();
    await _pump(tester, _tall);
    await _fillAll(tester);
    await tester.tap(find.text('Ajouter un ingrédient'));
    await tester.tap(find.text('Ajouter un ingrédient'));
    await tester.pump();
    final names = _field('Ingrédient (ex. tomate)');
    await tester.enterText(names.at(0), 'tomate');
    await tester.enterText(names.at(1), ' oignon ');
    await tester.enterText(names.at(2), 'sel'); // sans effet sur le score
    await tester.enterText(_field('Qté').at(0), 'beaucoup');
    await tester.pump();
    expect(find.text('Il manque la quantité de « tomate » et « oignon ».'),
        findsOneWidget);
  });

  // ── Publication ──────────────────────────────────────────────────────────

  testWidgets('publier : recette envoyée, catalogue à relire, fiche ouverte',
      (tester) async {
    final publisher = _Publisher();
    final api = FakePublishApi(recipePublisher: publisher);
    final opened = await _pumpInApp(tester, api);
    await _fillAll(tester);
    await tester.tap(find.text('Gluten'));
    await tester.tap(find.text('Soja'));
    await tester.tap(find.text('Gluten')); // décoché
    await tester.tap(find.text('Rapide'));
    await tester.pump();
    expect([
      for (final chip in tester.widgetList<ToggleChip>(find.byType(ToggleChip)))
        if (chip.selected) chip.label,
    ], [
      'Plat principal',
      'Végan',
      'Soja',
      'Rapide',
    ]);

    await tester.tap(find.text('Publier'));
    await tester.pump();
    expect(find.text('Publication…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(api.cacheInvalidations, 0);

    final draft = publisher.drafts.single;
    expect(draft.title, 'Curry de lentilles');
    expect(draft.photo, File(_photoPath).readAsBytesSync());
    expect(draft.durationMinutes, 25);
    expect(draft.portions, 4);
    expect(draft.dishTypeId, 5);
    expect(draft.dietId, 3);
    expect(draft.ingredients, ['200 g de lentilles']);
    expect(draft.steps, ['Cuire.']);
    expect(draft.allergens, [12]);
    expect(draft.occasions, [9]);

    publisher.answers.single.complete('r42');
    await tester.pumpAndSettle();
    expect(api.cacheInvalidations, 1);
    expect(find.text(_published), findsOneWidget);
    expect(find.text('Fiche recette'), findsOneWidget);
    expect(opened.toSet().single, isA<Map<String, String>>());
    expect(opened.first, {'id': 'r42'});

    // La fiche remplace le formulaire : retour à l'accueil, pas au formulaire.
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.text('Accueil'), findsOneWidget);
  });

  testWidgets('pendant l\'envoi, « Publier » et la photo sont inactifs',
      (tester) async {
    final publisher = _Publisher();
    await _pump(tester, _tall, api: FakePublishApi(recipePublisher: publisher));
    await _fillAll(tester);
    await tester.tap(find.text('Publier'));
    await tester.pump();
    await tester.tap(find.text('Publication…'));
    await tester.pump();
    expect(publisher.drafts, hasLength(1));

    // Ni changement de photo pendant l'envoi.
    expect(find.text('Changer'), findsNothing);
    expect(
        tester
            .widget<InkWell>(find
                .ancestor(
                    of: find.byType(Image), matching: find.byType(InkWell))
                .first)
            .onTap,
        isNull);
  });

  // Deux appuis avant que l'écran ne soit redessiné : le bouton est encore
  // actif au second.
  testWidgets('double appui très rapproché sur « Publier » : un seul envoi',
      (tester) async {
    final publisher = _Publisher();
    final api = FakePublishApi(recipePublisher: publisher);
    final opened = await _pumpInApp(tester, api);
    await _fillAll(tester);
    await tester.tap(find.text('Publier'));
    await tester.tap(find.text('Publier'));
    await tester.pump();
    expect(publisher.drafts, hasLength(1));
    expect(find.text('Publication…'), findsOneWidget);

    publisher.answers.single.complete('r42');
    await tester.pumpAndSettle();
    expect(find.text('Fiche recette'), findsOneWidget);
    expect(opened.first, {'id': 'r42'});
  });

  testWidgets('refus du serveur : message, saisie gardée, nouvel essai',
      (tester) async {
    final publisher = _Publisher();
    final api = FakePublishApi(recipePublisher: publisher);
    final opened = await _pumpInApp(tester, api);
    await _fillAll(tester);
    await tester.tap(find.text('Publier'));
    await tester.pump();
    publisher.answers.single
        .completeError(const PublishException('Titre déjà pris.'));
    await tester.pumpAndSettle();

    expect(find.text('Titre déjà pris.'), findsOneWidget);
    expect(find.text('Prête à être publiée'), findsOneWidget);
    expect(find.text(_published), findsNothing);
    expect(opened, isEmpty);
    expect(api.cacheInvalidations, 0);
    expect(_texts(tester, 'Ingrédient (ex. tomate)'), ['lentilles']);

    await tester.tap(find.text('Publier'));
    await tester.pump();
    expect(find.text('Titre déjà pris.'), findsNothing);
    expect(publisher.drafts, hasLength(2));
    publisher.answers.last.complete('r1');
    await tester.pumpAndSettle();
    expect(find.text('Fiche recette'), findsOneWidget);
  });

  testWidgets('sans compte : le dire au lieu d\'envoyer', (tester) async {
    await _pump(tester, _tall);
    await _fillAll(tester);
    await tester.tap(find.text('Publier'));
    await tester.pump();
    expect(find.text('Connecte-toi pour publier une recette.'), findsOneWidget);
    expect(find.text('Publier'), findsOneWidget);
  });

  testWidgets('page fermée pendant l\'envoi : ni message, ni fiche ouverte',
      (tester) async {
    for (final refused in [false, true]) {
      final publisher = _Publisher();
      final api = FakePublishApi(recipePublisher: publisher);
      final opened = await _pumpInApp(tester, api);
      await _fillAll(tester);
      await tester.tap(find.text('Publier'));
      await tester.pump();
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Nouvelle recette'), findsNothing);

      if (refused) {
        publisher.answers.single
            .completeError(const PublishException('Refusé.'));
      } else {
        publisher.answers.single.complete('r42');
      }
      await tester.pumpAndSettle();
      expect(api.cacheInvalidations, refused ? 0 : 1);
      expect(opened, isEmpty);
      expect(find.text(_published), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  // ── Photo ────────────────────────────────────────────────────────────────

  testWidgets('photo : annulée, illisible, puis choisie', (tester) async {
    await _pump(tester, _tall);
    const unreadable = 'Impossible d\'ouvrir cette photo.';

    await _pickPhoto(tester, null);
    expect(find.text('Ajouter une photo'), findsOneWidget);
    expect(find.text(unreadable), findsNothing);

    await _pickPhoto(tester, 'fichier/absent.jpg');
    expect(find.text('Ajouter une photo'), findsOneWidget);
    expect(find.text(unreadable), findsOneWidget);

    await _pickPhoto(tester, _photoPath);
    expect(find.text('Changer'), findsOneWidget);
    expect(find.text('Ajouter une photo'), findsNothing);
    expect(find.text(unreadable), findsNothing);

    // Nouveau choix illisible : la photo déjà choisie reste.
    await _pickPhoto(tester, 'fichier/absent.jpg');
    expect(find.text('Changer'), findsOneWidget);
    expect(find.text(unreadable), findsOneWidget);
  });

  // ── Pseudo et suggestions ────────────────────────────────────────────────

  testWidgets('aperçu signé du pseudo', (tester) async {
    await _pump(tester, _tall,
        api: FakePublishApi(
            profile: () async =>
                const PublicProfile(userId: 'u', pseudo: 'marie')));
    expect(find.text('@marie  ·  4 portions'), findsOneWidget);
    await tester.enterText(_field('Ex. 30'), '30');
    await tester.pump();
    expect(find.text('@marie  ·  30 min  ·  4 portions'), findsOneWidget);
  });

  testWidgets('pseudo absent ou non lu : aperçu sans signature',
      (tester) async {
    for (final profile in <Future<PublicProfile?> Function()>[
      () async => null,
      () async => throw const SocialException('Profil indisponible.'),
    ]) {
      await _pump(tester, _tall, api: FakePublishApi(profile: profile));
      expect(find.text('4 portions'), findsOneWidget);
      expect(find.text('Profil indisponible.'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('suggestions : choisir remplit le champ et compte',
      (tester) async {
    _useRealScores();
    await _pump(tester, _tall,
        api: FakePublishApi(
            previews: () async => [
                  _preview(['200 g de lentilles corail', '2 tomates']),
                ]));
    final name = _field('Ingrédient (ex. tomate)');
    // « corail » seul n'est pas reconnu : la pastille ne vient que du choix.
    await tester.enterText(name, 'corail');
    await tester.pumpAndSettle();
    expect(
        find.byTooltip('Reconnu : compte dans le score carbone'), findsNothing);
    await tester.tap(find.text('lentilles corail'));
    await tester.pumpAndSettle();
    expect(_texts(tester, 'Ingrédient (ex. tomate)'), ['lentilles corail']);
    expect(find.byTooltip('Reconnu : compte dans le score carbone'),
        findsOneWidget);
  });

  testWidgets('suggestions non chargées : le champ reste utilisable',
      (tester) async {
    await _pump(tester, _tall,
        api: FakePublishApi(previews: () async => throw Exception('panne')));
    await tester.enterText(_field('Ingrédient (ex. tomate)'), 'tomate');
    await tester.pumpAndSettle();
    expect(_texts(tester, 'Ingrédient (ex. tomate)'), ['tomate']);
    expect(find.textContaining('panne'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('page fermée pendant le chargement', (tester) async {
    final previews = Completer<List<RecipePreview>>();
    final profile = Completer<PublicProfile?>();
    await _pumpInApp(
        tester,
        FakePublishApi(
            previews: () => previews.future, profile: () => profile.future));
    await tester.tap(find.text('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle recette'), findsNothing);
    previews.complete([
      _preview(['2 tomates'])
    ]);
    profile.complete(const PublicProfile(userId: 'u', pseudo: 'marie'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('sans contrôleur fourni, la page crée et libère le sien',
      (tester) async {
    setScreenSize(tester, _tall);
    await tester.pumpWidget(const MaterialApp(home: PublishRecipePage()));
    await tester.pumpAndSettle();
    await tester.enterText(
        _field('Ex. Curry de lentilles corail'), 'Curry de lentilles');
    await tester.pump();
    final field = tester
        .widget<TextField>(_field('Ex. Curry de lentilles corail'))
        .controller!;
    await tester.pumpWidget(const SizedBox());
    expect(() => field.addListener(() {}), throwsFlutterError);
    expect(tester.takeException(), isNull);
  });

  // ── Portions ─────────────────────────────────────────────────────────────

  testWidgets('portions tapées : de 1 à 50, champ vidé repris à 4',
      (tester) async {
    await _pump(tester, _tall);
    await _fillAll(tester);
    const less = 'Une portion de moins', more = 'Une portion de plus';
    final field = find.descendant(
        of: find
            .ancestor(of: find.byTooltip(less), matching: find.byType(Row))
            .first,
        matching: find.byType(TextField));
    Future<void> type(String text) async {
      await tester.enterText(field, text);
      await tester.pump();
    }

    await type('1');
    expect(find.text('25 min  ·  1 portion'), findsOneWidget);
    expect(_enabled(tester, less), isFalse);
    expect(_enabled(tester, more), isTrue);

    await type('2');
    expect(find.text('25 min  ·  2 portions'), findsOneWidget);

    await type('50');
    expect(_enabled(tester, less), isTrue);
    expect(_enabled(tester, more), isFalse);

    for (final wrong in ['0', '51', 'deux']) {
      await type(wrong);
      expect(find.text('25 min'), findsOneWidget);
      expect(find.text('Il manque les portions (de 1 à 50).'), findsOneWidget);
    }

    await type('');
    expect(_enabled(tester, less), isFalse);
    await tester.tap(find.byTooltip(more));
    await tester.pump();
    expect(find.text('25 min  ·  4 portions'), findsOneWidget);
  });

  // ── Ingrédients et étapes ────────────────────────────────────────────────

  testWidgets('ingrédients : ajouter, choisir l\'unité, retirer au milieu',
      (tester) async {
    await _pump(tester, _tall);
    const remove = 'Retirer cet ingrédient';
    expect(_enabled(tester, remove), isFalse); // toujours une ligne au moins

    await tester.tap(find.text('Ajouter un ingrédient'));
    await tester.tap(find.text('Ajouter un ingrédient'));
    await tester.pump();
    final names = _field('Ingrédient (ex. tomate)');
    for (final (i, (quantity, name, unit)) in [
      ('100', 'farine', 'kg'),
      ('2', 'oeuf', 'pièce(s)'),
      ('3', 'huile', 'c. à soupe'),
    ].indexed) {
      await tester.enterText(_field('Qté').at(i), quantity);
      await tester.enterText(names.at(i), name);
      await tester.tap(find.text('g').first); // unité encore par défaut
      await tester.pumpAndSettle();
      await tester.tap(find.text(unit).last);
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byTooltip(remove).at(1));
    await tester.pumpAndSettle();
    expect(_texts(tester, 'Qté'), ['100', '3']);
    expect(_texts(tester, 'Ingrédient (ex. tomate)'), ['farine', 'huile']);
    expect(find.text('kg'), findsOneWidget);
    expect(find.text('c. à soupe'), findsOneWidget);
    expect(find.text('pièce(s)'), findsNothing);

    await tester.tap(find.byTooltip(remove).at(0));
    await tester.pumpAndSettle();
    expect(_texts(tester, 'Ingrédient (ex. tomate)'), ['huile']);
    expect(_enabled(tester, remove), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('étapes : ajouter, numéroter, retirer au milieu', (tester) async {
    final publisher = _Publisher();
    await _pump(tester, _tall, api: FakePublishApi(recipePublisher: publisher));
    await _fillAll(tester);
    const remove = 'Retirer cette étape';
    expect(_enabled(tester, remove), isFalse);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Ajouter une étape'));
      await tester.pump();
    }
    await tester.enterText(_field('Étape 2'), 'Égoutter');
    await tester.enterText(_field('Étape 3'), 'Servir');
    await tester.pump();
    expect(find.text('4'), findsNWidgets(2)); // pastille, et 4 portions

    await tester.tap(find.byTooltip(remove).at(1));
    await tester.pumpAndSettle();
    expect(_texts(tester, 'Étape 2'), ['Servir']);
    expect(_texts(tester, 'Étape 3'), ['']);
    expect(_field('Étape 4'), findsNothing);

    // L'étape vide n'est pas envoyée.
    await tester.tap(find.text('Publier'));
    await tester.pump();
    expect(publisher.drafts.single.steps, ['Cuire.', 'Servir']);
  });

  testWidgets('double appui très rapproché sur une croix : une seule ligne',
      (tester) async {
    await _pump(tester, _tall);
    for (final (remove, add, hints) in [
      (
        'Retirer cette étape',
        'Ajouter une étape',
        ['Ex. Rincer les lentilles, puis…', 'Étape 2', 'Étape 3'],
      ),
      (
        'Retirer cet ingrédient',
        'Ajouter un ingrédient',
        ['Ingrédient (ex. tomate)'],
      ),
    ]) {
      await tester.tap(find.text(add));
      await tester.tap(find.text(add));
      await tester.pump();
      List<String> texts() => [for (final h in hints) ..._texts(tester, h)];
      for (final (i, text) in ['un', 'deux', 'trois'].indexed) {
        final field =
            hints.length == 1 ? _field(hints.single).at(i) : _field(hints[i]);
        await tester.enterText(field, text);
      }
      await tester.pump();

      await tester.tap(find.byTooltip(remove).at(0));
      await tester.tap(find.byTooltip(remove).at(0));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(texts(), ['deux', 'trois']);

      // Deux croix différentes : la dernière ligne reste.
      await tester.tap(find.byTooltip(remove).at(0));
      await tester.tap(find.byTooltip(remove).at(1));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(texts(), ['trois']);
    }
  });

  testWidgets('saisie au milieu d\'un mot : curseur et clavier gardés',
      (tester) async {
    await _pump(tester, _tall);
    for (final hint in [
      'Ex. Curry de lentilles corail',
      'Qté',
      'Ingrédient (ex. tomate)',
      'Ex. Rincer les lentilles, puis…',
    ]) {
      await tester.showKeyboard(_field(hint));
      for (final (text, offset) in [('toate', 5), ('tomate', 3)]) {
        tester.testTextInput.updateEditingValue(TextEditingValue(
            text: text, selection: TextSelection.collapsed(offset: offset)));
        await tester.pump();
      }
      final editable = tester.widget<EditableText>(find.descendant(
          of: _field(hint), matching: find.byType(EditableText)));
      expect(editable.controller.text, 'tomate', reason: hint);
      expect(editable.controller.selection.baseOffset, 3, reason: hint);
      expect(editable.focusNode.hasFocus, isTrue, reason: hint);
    }
  });

  testWidgets('passage téléphone ↔ ordinateur : la saisie reste',
      (tester) async {
    await _pump(tester, _tall);
    await _fillAll(tester);
    tester.view.physicalSize = const Size(375, 3000);
    await tester.pumpAndSettle();
    expect(find.text('Prête à être publiée'), findsOneWidget);
    expect(_texts(tester, 'Ingrédient (ex. tomate)'), ['lentilles']);
    tester.view.physicalSize = _tall;
    await tester.pumpAndSettle();
    expect(find.text('Prête à être publiée'), findsOneWidget);
    expect(_texts(tester, 'Ex. Rincer les lentilles, puis…'), ['Cuire. ']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deux colonnes dès 900 px, ingrédient sur une ligne dès 480 px',
      (tester) async {
    await _pump(tester, _tall);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    Future<void> resize(double width) async {
      tester.view.physicalSize = Size(width, 3000);
      await tester.pumpAndSettle();
    }

    await resize(900);
    expect(tester.getTopLeft(find.text('Titre')).dx, greaterThan(340));
    await resize(899);
    expect(tester.getTopLeft(find.text('Titre')).dx, lessThan(340));

    // 64 px de marges entre le bord de la page et les champs.
    await resize(480 + 64);
    expect(top('Qté'), top('Ingrédient (ex. tomate)'));
    await resize(479 + 64);
    expect(top('Qté'), greaterThan(top('Ingrédient (ex. tomate)')));
  });

  // ── Scores en direct ─────────────────────────────────────────────────────

  testWidgets('scores : vide, non reconnu, puis calculés à la frappe',
      (tester) async {
    _useRealScores();
    await _pump(tester, _tall);
    expect(find.text('Ajoute des ingrédients pour voir les scores.'),
        findsOneWidget);

    final name = _field('Ingrédient (ex. tomate)');
    await tester.enterText(name, 'xyzzy');
    await tester.pump();
    expect(
        find.text('Pas encore de score carbone : 0 ingrédient(s) reconnu(s) '
            'sur 1. Il en faut au moins les trois quarts.'),
        findsOneWidget);
    expect(
        find.byTooltip('Pas reconnu : ne compte pas dans le score. Essaie une '
            'suggestion.'),
        findsOneWidget);

    await tester.enterText(name, 'sel');
    await tester.pump();
    expect(find.byTooltip('Négligeable (eau, sel…) : sans effet sur le score'),
        findsOneWidget);

    await tester.enterText(name, 'tomate');
    await tester.enterText(_field('Qté'), '400');
    await tester.pump();
    expect(find.byType(CarbonBadge), findsOneWidget);
    expect(find.byType(HealthBadge), findsOneWidget);
    expect(find.textContaining(RegExp(r'^Impact .+ : ')), findsOneWidget);
    final health = find.textContaining(RegExp(
        r'^Note santé .+ : \d+ kcal pour 100 g, \d+ kcal par portion\.$'));
    expect(health, findsOneWidget);
    expect(
        find.textContaining(RegExp(r'^(De|Hors) saison en ')), findsOneWidget);

    // Moins de portions : davantage de calories chacune, sans autre saisie.
    final before = tester.widget<Text>(health).data;
    await tester.tap(find.byTooltip('Une portion de moins'));
    await tester.pump();
    expect(tester.widget<Text>(health).data, isNot(before));
  });

  testWidgets('téléphone : mêmes scores, dans le formulaire', (tester) async {
    _useRealScores();
    await _pump(tester, const Size(375, 3000));
    await tester.enterText(_field('Ingrédient (ex. tomate)'), 'tomate');
    await tester.pump();
    expect(find.byType(CarbonBadge), findsOneWidget);
    expect(find.text('Scores en direct'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
