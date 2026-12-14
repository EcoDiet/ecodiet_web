import 'dart:async';

import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/models/taste_profile.dart';
import 'package:eco_diet_v0/models/user.dart' as models;
import 'package:eco_diet_v0/pages/create_account/account_step.dart';
import 'package:eco_diet_v0/pages/create_account/choice_steps.dart';
import 'package:eco_diet_v0/pages/create_account/create_account_controller.dart';
import 'package:eco_diet_v0/pages/create_account/create_account_page.dart';
import 'package:eco_diet_v0/pages/create_account/onboarding_layout.dart';
import 'package:eco_diet_v0/pages/taste/taste_swipe_deck.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/utils/app_colors.dart';
import 'package:eco_diet_v0/widgets/account/account_choices.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import '../helpers/fake_signup_api.dart';
import '../helpers/screen.dart';

RecipePreview _preview(String id,
        {String ingredient = 'tomate', String diet = 'vegan'}) =>
    RecipePreview(
      recipeId: id,
      title: 'Recette $id',
      photo: '',
      durationMinutes: 20,
      dishTypeLabel: 'dessert',
      dietLabel: diet,
      ingredients: [ingredient],
    );

/// Fausse API qui propose deux recettes.
FakeSignupApi _fakeApi() =>
    FakeSignupApi(previews: () async => [_preview('a'), _preview('b')]);

/// La page avec un contrôleur relié à la fausse API, libéré avec elle comme
/// dans l'app.
class _Page extends StatefulWidget {
  const _Page(this.api);

  final FakeSignupApi api;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  late final _controller = CreateAccountController(api: widget.api);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CreateAccountPage(controller: _controller);
}

/// Plus large qu'un téléphone, mais sous le seuil « ordinateur » : la police des
/// tests est plus large que la vraie.
const _phone = Size(600, 1200);
const _desktop = Size(1300, 1200);

Future<void> _pump(WidgetTester tester, FakeSignupApi api,
    {Size size = _phone}) async {
  setScreenSize(tester, size);
  await tester.pumpWidget(MaterialApp(
    home: _Page(api),
    routes: {'/login': (_) => const Scaffold(body: Text('Page connexion'))},
  ));
  await tester.pumpAndSettle();
}

Finder _field(String hint) => find.widgetWithText(TextField, hint);

const _firstName = 'Jean';
const _lastName = 'Dupont';
const _email = 'jean@exemple.com';
const _pseudo = 'jean_du_94';
const _password = '8 caractères minimum';
const _confirm = 'Répète le mot de passe';

/// Délai avant la vérification du pseudo, avec un peu de marge.
const _afterDebounce = Duration(milliseconds: 460);

/// Remplit l'étape 1, sans attendre la vérification du pseudo.
Future<void> _fillAccount(WidgetTester tester) async {
  await tester.enterText(_field(_firstName), ' Ana ');
  await tester.enterText(_field(_lastName), ' Martin ');
  await tester.enterText(_field(_email), ' ana@exemple.fr ');
  await tester.enterText(_field(_password), ' motdepasse ');
  await tester.enterText(_field(_confirm), ' motdepasse ');
  await tester.enterText(_field(_pseudo), ' ana_m ');
}

Future<void> _continue(WidgetTester tester,
    [String label = 'Continuer']) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.arrow_back_rounded));
  await tester.pumpAndSettle();
}

/// Choisit « Aucune allergie » et arrive aux cartes, sans attendre la fin d'un
/// chargement (dont l'indicateur tourne sans arrêt).
Future<void> _openTaste(WidgetTester tester,
    {String label = 'Aucune, continuer'}) async {
  await tester.tap(find.text(label));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

/// De l'étape 1 à l'étape [step] (2 à 5), en ne remplissant que l'obligatoire.
Future<void> _goTo(WidgetTester tester, int step) async {
  await _fillAccount(tester);
  await tester.pump(_afterDebounce);
  await _continue(tester);
  if (step > 2) await _continue(tester);
  if (step > 3) {
    await tester.tap(find.text('Manger équilibré'));
    await tester.pump();
    await _continue(tester);
  }
  if (step > 4) {
    await tester.tap(find.text('Végan'));
    await tester.pump();
    await _continue(tester);
  }
}

/// Swipe toutes les cartes restantes avec le bouton [tooltip].
Future<void> _swipeAll(WidgetTester tester,
    {String tooltip = 'Ça me tente'}) async {
  while (find.byTooltip(tooltip).evaluate().isNotEmpty) {
    await tester.tap(find.byTooltip(tooltip));
    await tester.pumpAndSettle();
  }
}

/// Ce que le clavier vise : un champ par son exemple, un bouton par son texte.
String _focused(WidgetTester tester) {
  final here = find.byElementPredicate(
      (e) => e == FocusManager.instance.primaryFocus!.context);
  Finder inside(Type type) =>
      find.descendant(of: here, matching: find.byType(type));
  if (inside(Image).evaluate().isNotEmpty) return 'logo';
  final field = find.ancestor(of: here, matching: find.byType(TextField));
  // « Afficher » est dans un champ, mais c'est un bouton.
  final isButton = inside(Text).evaluate().isNotEmpty;
  if (field.evaluate().isNotEmpty && !isButton) {
    return tester.widget<TextField>(field.first).decoration!.hintText!;
  }
  return tester.widget<Text>(inside(Text).first).data!;
}

void _expectStep(int step) =>
    expect(find.text('Étape $step sur 6'), findsWidgets);

bool _enabled(WidgetTester tester, String label) => tester
    .widget<ButtonStyleButton>(find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton)))
    .enabled;

const _finish = 'Terminer l\'inscription';
const _skip = 'Passer et terminer l\'inscription';
const _swipeHelp = 'Glisse à droite si ça te tente, à gauche sinon. '
    'Le cœur met la recette de côté dans tes favoris. '
    'Touche une carte pour voir la recette en détail.';
const _swipeThanks = 'Merci ! Tes suggestions tiendront compte de tes goûts.';

void main() {
  group('étape 1 : compte', () {
    testWidgets('toutes les erreurs sont affichées ensemble', (tester) async {
      final api = _fakeApi();
      await _pump(tester, api);
      await tester.enterText(_field(_password), 'court');
      await _continue(tester);

      expect(
        find.text('Le prénom est requis.\n'
            'Le nom est requis.\n'
            'Adresse e-mail invalide.\n'
            'Le pseudo est requis.\n'
            'Le mot de passe doit contenir au moins 8 caractères.\n'
            'Les mots de passe ne correspondent pas.'),
        findsOneWidget,
      );
      _expectStep(1);
      expect(api.checkedPseudos, isEmpty);
    });

    testWidgets('des espaces seuls ne comptent pas, l\'e-mail est contrôlé',
        (tester) async {
      await _pump(tester, _fakeApi());
      await _fillAccount(tester);
      await tester.enterText(_field(_firstName), '   ');
      await tester.enterText(_field(_email), 'ana@exemple');
      await tester.pump(_afterDebounce);
      await _continue(tester);

      expect(find.text('Le prénom est requis.\nAdresse e-mail invalide.'),
          findsOneWidget);
      _expectStep(1);
    });

    testWidgets(
        'e-mail : aucune « disponibilité » affichée, l\'inscription '
        'seule peut trancher', (tester) async {
      await _pump(tester, _fakeApi());
      await tester.enterText(_field(_email), 'deja.inscrit@exemple.fr');
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('E-mail disponible'), findsNothing);
      expect(find.text('E-mail déjà utilisé'), findsNothing);
    });

    testWidgets('pseudo libre : vérifié après 450 ms sans frappe',
        (tester) async {
      final answer = Completer<bool>();
      final api = _fakeApi()..pseudoFree = (_) => answer.future;
      await _pump(tester, api);

      await tester.enterText(_field(_pseudo), 'anna');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.enterText(_field(_pseudo), ' ana ');
      await tester.pump(const Duration(milliseconds: 440));
      expect(api.checkedPseudos, isEmpty);
      expect(find.text('Vérification du pseudo…'), findsNothing);

      await tester.pump(const Duration(milliseconds: 20));
      expect(api.checkedPseudos, ['ana']);
      expect(find.text('Vérification du pseudo…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      answer.complete(true);
      await tester.pump();
      expect(find.text('Vérification du pseudo…'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.widget<Text>(find.text('Pseudo disponible')).style!.color,
          AppColors.green);

      // Champ vidé : plus aucun message.
      await tester.enterText(_field(_pseudo), '');
      await tester.pump(_afterDebounce);
      expect(find.text('Pseudo disponible'), findsNothing);
      expect(api.checkedPseudos, ['ana']);
    });

    testWidgets('pseudo pris : signalé en rouge, on ne continue pas',
        (tester) async {
      final api = _fakeApi()..pseudoFree = (_) async => false;
      await _pump(tester, api);
      await _fillAccount(tester);
      await tester.pump(_afterDebounce);
      await tester.pump();

      expect(tester.widget<Text>(find.text('Pseudo déjà utilisé')).style!.color,
          AppColors.error);
      await _continue(tester);
      expect(find.text('Ce pseudo est déjà pris.'), findsOneWidget);
      _expectStep(1);
      expect(api.checkedPseudos, ['ana_m']);
    });

    testWidgets('« Continuer » pendant la vérification : on fait patienter',
        (tester) async {
      final answer = Completer<bool>();
      final api = _fakeApi()..pseudoFree = (_) => answer.future;
      await _pump(tester, api);
      await _fillAccount(tester);
      await tester.pump(_afterDebounce);
      await tester.tap(find.text('Continuer'));
      await tester.pump();

      expect(find.text('Vérification en cours, réessaie dans un instant.'),
          findsOneWidget);
      _expectStep(1);
      answer.complete(true);
      await tester.pumpAndSettle();
      _expectStep(1);
    });

    testWidgets('« Continuer » avant le délai : le pseudo est vérifié aussitôt',
        (tester) async {
      final answer = Completer<bool>();
      final api = _fakeApi()..pseudoFree = (_) => answer.future;
      await _pump(tester, api);
      await _fillAccount(tester);
      await tester.tap(find.text('Continuer'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(api.checkedPseudos, ['ana_m']);
      _expectStep(1);

      answer.complete(true);
      await tester.pumpAndSettle();
      _expectStep(2);
    });

    testWidgets('pseudo changé : l\'ancienne réponse ne sert plus',
        (tester) async {
      final api = _fakeApi()..pseudoFree = (pseudo) async => pseudo == 'ana_m';
      await _pump(tester, api);
      await _fillAccount(tester);
      await tester.pump(_afterDebounce);
      await tester.pump();
      expect(find.text('Pseudo disponible'), findsOneWidget);

      await tester.enterText(_field(_pseudo), 'deja_pris');
      await tester.pump();
      expect(find.text('Pseudo disponible'), findsNothing);
      await _continue(tester);
      expect(find.text('Ce pseudo est déjà pris.'), findsOneWidget);
      _expectStep(1);
      expect(api.checkedPseudos, ['ana_m', 'deja_pris']);
    });

    testWidgets('réponse lente d\'un ancien pseudo : ne ramène pas en arrière',
        (tester) async {
      final slow = Completer<bool>();
      final api = _fakeApi()
        ..pseudoFree =
            (pseudo) => pseudo == 'ana_m' ? slow.future : Future.value(true);
      await _pump(tester, api);
      await _fillAccount(tester);
      await tester.tap(find.text('Continuer'));
      await tester.pump();
      await tester.enterText(_field(_pseudo), 'autre');
      await tester.pump(_afterDebounce);
      await _continue(tester);
      await _continue(tester);
      _expectStep(3);

      slow.complete(true);
      await tester.pumpAndSettle();
      _expectStep(3);
      expect(find.byType(GoalStep), findsOneWidget);
    });

    testWidgets('pseudo au mauvais format : dit sous le champ et au contrôle',
        (tester) async {
      final api = _fakeApi();
      await _pump(tester, api);
      await _fillAccount(tester);
      await tester.enterText(_field(_pseudo), 'an');
      await tester.pump(_afterDebounce);
      expect(
          tester.widget<Text>(find.text('3 caractères au moins.')).style!.color,
          AppColors.error);
      await _continue(tester);
      expect(find.text('Pseudo : 3 caractères au moins.'), findsOneWidget);
      _expectStep(1);

      await tester.enterText(_field(_pseudo), 'Ana é');
      await tester.pump(_afterDebounce);
      expect(
          find.text('Lettres sans accent, chiffres, point ou tiret bas, sans '
              'espace.'),
          findsOneWidget);
      expect(api.checkedPseudos, isEmpty);
    });

    testWidgets('mots de passe : cachés, affichables séparément, et robustesse',
        (tester) async {
      await _pump(tester, _fakeApi());
      bool hidden(String hint) =>
          tester.widget<TextField>(_field(hint)).obscureText;
      expect((hidden(_password), hidden(_confirm)), (true, true));

      await tester.tap(find.text('Afficher').first);
      await tester.pump();
      expect((hidden(_password), hidden(_confirm)), (false, true));
      await tester.tap(find.text('Afficher'));
      await tester.pump();
      expect((hidden(_password), hidden(_confirm)), (false, false));
      await tester.tap(find.text('Masquer').first);
      await tester.pump();
      expect((hidden(_password), hidden(_confirm)), (true, false));

      expect(find.text('Faible'), findsNothing);
      await tester.enterText(_field(_password), 'abcdefgh');
      await tester.pump();
      expect(find.text('Faible'), findsOneWidget);
      await tester.enterText(_field(_password), 'Abcdef1!');
      await tester.pump();
      expect(find.text('Excellent'), findsOneWidget);
    });

    testWidgets('« Se connecter », le logo et la flèche ouvrent la connexion',
        (tester) async {
      for (final target in [
        find.text('Se connecter'),
        find.byType(Image),
        find.byIcon(Icons.arrow_back_rounded),
      ]) {
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, _fakeApi());
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(find.text('Page connexion'), findsOneWidget);
        expect(find.byType(CreateAccountPage), findsNothing);
      }
    });
  });

  group('étapes 2 à 5', () {
    testWidgets('téléphone : de l\'étape 1 à l\'étape 6', (tester) async {
      await _pump(tester, _fakeApi());
      expect(find.byType(OnboardingBrandingPanel), findsNothing);
      await _goTo(tester, 2);
      _expectStep(2);
      expect(
          find.text('Ces informations nous permettent de personnaliser tes '
              'recettes.'),
          findsOneWidget);
      // Rien n'est obligatoire à l'étape 2.
      await _continue(tester);
      _expectStep(3);

      expect(_enabled(tester, 'Continuer'), isFalse);
      await tester.tap(find.text('Perdre du poids'));
      await tester.tap(find.text('Manger équilibré'));
      await tester.pump();
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      await _continue(tester);
      _expectStep(4);

      expect(_enabled(tester, 'Continuer'), isFalse);
      await tester.tap(find.text('Végan'));
      await tester.pump();
      await _continue(tester);
      _expectStep(5);

      // Le bouton suit le choix des allergies.
      expect(find.text('Aucune, continuer'), findsOneWidget);
      await tester.tap(find.text('Gluten'));
      await tester.pump();
      expect(find.text('Continuer'), findsOneWidget);
      await tester.tap(find.text('Gluten'));
      await tester.pump();
      await _openTaste(tester);
      _expectStep(6);
      expect(find.text(_swipeHelp), findsOneWidget);
    });

    testWidgets('ordinateur : panneau vert et titre de chaque étape',
        (tester) async {
      await _pump(tester, _fakeApi(), size: _desktop);
      expect(tester.takeException(), isNull);
      expect(find.byType(OnboardingBrandingPanel), findsOneWidget);
      expect(find.text('Créer un compte'), findsOneWidget);
      expect(find.text('Étape 1 sur 6'), findsNWidgets(2));

      await _goTo(tester, 5);
      expect(find.text('Mes intolérances'), findsOneWidget);
      expect(find.text('Étape 5 sur 6'), findsNWidgets(2));
      for (final title in ['Mon régime', 'Mon objectif', 'Mon profil']) {
        await _back(tester);
        expect(find.text(title), findsOneWidget);
      }
    });

    testWidgets('téléphone tourné ou fenêtre agrandie : l\'étape reste',
        (tester) async {
      await _pump(tester, _fakeApi());
      await _goTo(tester, 4);
      expect(find.byType(DietStep), findsOneWidget);
      for (final size in [_desktop, _phone]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(find.byType(DietStep), findsOneWidget);
        expect(find.byType(AccountStep), findsNothing);
        _expectStep(4);
      }
      await _back(tester);
      expect(find.byType(GoalStep), findsOneWidget);
    });

    for (final (from, to) in [(_phone, _desktop), (_desktop, _phone)]) {
      testWidgets(
          'largeur changée pendant le passage à l\'étape suivante '
          '(${from.width.round()} → ${to.width.round()})', (tester) async {
        await _pump(tester, _fakeApi(), size: from);
        await _goTo(tester, 4);
        tester.takeException();
        await tester.tap(find.text('Végan'));
        await tester.pump();
        await tester.tap(find.text('Continuer'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        setScreenSize(tester, to);
        await tester.pumpAndSettle();
        tester.takeException();
        _expectStep(5);
        expect(find.byType(AllergyStep).hitTestable(), findsOneWidget);
        expect(find.byType(DietStep).hitTestable(), findsNothing);
      });
    }

    testWidgets('changer de largeur garde les votes déjà donnés',
        (tester) async {
      await _pump(tester, _fakeApi());
      await _goTo(tester, 5);
      await _openTaste(tester);
      await tester.tap(find.byTooltip('Ça me tente'));
      await tester.pumpAndSettle();
      tester.view.physicalSize = _desktop;
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
    });

    testWidgets('retour en arrière : tout ce qui est saisi reste',
        (tester) async {
      final api = _fakeApi();
      await _pump(tester, api);
      await _goTo(tester, 2);
      await tester.tap(find.text('Femme'));
      await tester.enterText(_field('Ex : 170'), '165');
      await tester.pump();
      await _continue(tester);
      await _back(tester);
      expect(_texts(tester), ['165', '', '']);
      expect(
          tester
              .widgetList<GenderChip>(find.byType(GenderChip))
              .map((c) => c.selected),
          [false, true, false]);

      await _back(tester);
      _expectStep(1);
      expect(_texts(tester), [
        ' Ana ',
        ' Martin ',
        ' ana@exemple.fr ',
        ' ana_m ',
        ' motdepasse ',
        ' motdepasse ',
      ]);
      expect(find.text('Pseudo disponible'), findsOneWidget);
      // Le pseudo n'est pas vérifié une seconde fois.
      await _continue(tester);
      _expectStep(2);
      expect(api.checkedPseudos, ['ana_m']);
    });

    testWidgets('taille : chiffres seulement ; poids : tout est accepté',
        (tester) async {
      await _pump(tester, _fakeApi());
      await _goTo(tester, 2);
      await tester.enterText(_field('Ex : 170'), '1a6,5');
      await tester.enterText(_field('Ex : 68'), '60,5');
      await tester.pump();
      expect(_texts(tester), ['165', '60,5', '']);
    });
  });

  group('accessibilité', () {
    for (final size in [_phone, _desktop]) {
      testWidgets('le logo ramène à la connexion au clavier (${size.width})',
          (tester) async {
        await _pump(tester, _fakeApi(), size: size);
        bool onLogo() => find
            .descendant(
                of: find.byWidgetPredicate((w) => w is Focus),
                matching: find.byType(Image))
            .evaluate()
            .any((image) => Focus.of(image).hasPrimaryFocus);
        for (var i = 0; i < 12 && !onLogo(); i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
        }
        expect(onLogo(), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Page connexion'), findsOneWidget);
      });
    }

    for (final size in const [Size(1280, 800), Size(1920, 1080)]) {
      testWidgets('Tab : le logo, puis tout le formulaire (${size.width})',
          (tester) async {
        await _pump(tester, _fakeApi(), size: size);
        final order = <String>[];
        for (var i = 0; i < 8; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          order.add(_focused(tester));
        }
        expect(order, [
          'logo',
          'Retour',
          _firstName,
          _lastName,
          _email,
          _pseudo,
          _password,
          'Afficher',
        ]);
      });
    }

    testWidgets('Tab : jamais dans une étape passée', (tester) async {
      await _pump(tester, _fakeApi());
      await _fillAccount(tester);
      await tester.pump(_afterDebounce);
      await tester.showKeyboard(_field(_confirm));
      await _continue(tester);
      _expectStep(2);
      for (var i = 0; i < 14; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final context = FocusManager.instance.primaryFocus!.context!;
        expect(context.findAncestorWidgetOfExactType<AccountStep>(), isNull);
      }
      _expectStep(2);
    });

    testWidgets(
        'objectif, régime, allergie, genre et date : atteints par Tab '
        'avec un lecteur d\'écran', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _fakeApi());
      void expectButton(String label, {bool? selected}) => expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(
              label: label,
              isButton: true,
              isFocusable: true,
              hasTapAction: true,
              isSelected: selected));

      await _goTo(tester, 2);
      expectButton('Femme', selected: false);
      expectButton('Date de naissance, sélectionner une date');
      await _continue(tester);
      await tester.tap(find.text('Manger équilibré'));
      await tester.pump();
      expectButton('Manger équilibré : Adopter de meilleures habitudes',
          selected: true);
      await _continue(tester);
      await tester.tap(find.text('Végan'));
      await tester.pump();
      expectButton('Végan', selected: true);
      expectButton('Omnivore', selected: false);
      await _continue(tester);
      await tester.tap(find.text('Gluten'));
      await tester.pump();
      expectButton('Gluten', selected: true);
      // Pas la couleur seule : une coche aussi.
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      handle.dispose();
    });

    testWidgets('pseudo pris ou mal écrit : annoncé', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _fakeApi()..pseudoFree = (_) async => false);
      await tester.enterText(_field(_pseudo), 'ana_m');
      await tester.pump(_afterDebounce);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(find.text('Pseudo déjà utilisé')),
          isSemantics(label: 'Pseudo déjà utilisé', isLiveRegion: true));
      handle.dispose();
    });

    testWidgets('chaque champ porte son nom', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _fakeApi());
      await _fillAccount(tester);
      await tester.pump(_afterDebounce);
      for (final (hint, name) in [
        (_firstName, 'Prénom'),
        (_lastName, 'Nom'),
        (_email, 'E-mail'),
        (_pseudo, 'Pseudo'),
        (_password, 'Mot de passe'),
        (_confirm, 'Confirmer le mot de passe'),
      ]) {
        expect(tester.getSemantics(_field(hint)).label, contains(name));
      }
      handle.dispose();
    });

    // Voir login_page_test : sinon le navigateur perd des lettres.
    testWidgets('étape 1 : remplissage automatique coupé', (tester) async {
      await _pump(tester, _fakeApi());
      for (final field in tester.widgetList<TextField>(find.descendant(
          of: find.byType(AccountStep), matching: find.byType(TextField)))) {
        expect(field.autofillHints, isNull);
      }
    });

    for (final (device, size) in [
      ('petit téléphone', const Size(320, 568)),
      ('ordinateur bas', const Size(800, 420)),
    ]) {
      testWidgets('texte doublé, étapes 1 à 5, $device : rien ne déborde',
          (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        setScreenSize(tester, size);
        await tester.pumpWidget(MaterialApp(
          // La police de l'app : celle des tests, très large, fausse les
          // mesures.
          theme: ThemeData(textTheme: GoogleFonts.interTextTheme()),
          home: _Page(_fakeApi()),
        ));
        await tester.pumpAndSettle();
        Future<void> tap(String text) async {
          await tester.ensureVisible(find.text(text));
          await tester.pumpAndSettle();
          await tester.tap(find.text(text));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        await _fillAccount(tester);
        await tester.pump(_afterDebounce);
        await tap('Continuer');
        _expectStep(2);
        await tap('Continuer');
        await tap('Manger équilibré');
        await tap('Continuer');
        await tap('Végan');
        await tap('Continuer');
        await tap('Fruits à coque');
        _expectStep(5);
      });
    }
  });

  group('étape 6 : goûts', () {
    testWidgets('chargement puis cartes', (tester) async {
      final answer = Completer<List<RecipePreview>>();
      final api = _fakeApi()..previews = () => answer.future;
      await _pump(tester, api);
      await _goTo(tester, 5);
      expect(api.catalogReads, 0);
      await _openTaste(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(_enabled(tester, _skip), isTrue);

      answer.complete([_preview('a')]);
      await tester.pump();
      expect(find.byType(TasteSwipeDeck), findsOneWidget);
      expect(find.text('1 / 1'), findsOneWidget);
    });

    testWidgets('le régime et les allergies choisis filtrent les cartes',
        (tester) async {
      final api = _fakeApi()
        ..previews = () async => [
              _preview('a'),
              _preview('b', ingredient: 'saumon', diet: 'pescetarien'),
              _preview('c', ingredient: 'farine de blé'),
            ];
      await _pump(tester, api);
      await _goTo(tester, 5);
      await tester.tap(find.text('Gluten'));
      await tester.pump();
      await _openTaste(tester, label: 'Continuer');
      expect(
          tester
              .widget<TasteSwipeDeck>(find.byType(TasteSwipeDeck))
              .deck
              .map((r) => r.id),
          ['a']);
    });

    testWidgets('mêmes choix : le swipe fait est gardé ; sinon, rechargé',
        (tester) async {
      final api = _fakeApi();
      await _pump(tester, api);
      await _goTo(tester, 5);
      await _openTaste(tester);
      await _swipeAll(tester);
      expect(find.text(_swipeThanks), findsOneWidget);
      expect(find.text('Ton profil gourmand'), findsOneWidget);

      await _back(tester);
      // Cochée puis décochée : les choix sont les mêmes.
      await tester.tap(find.text('Gluten'));
      await tester.tap(find.text('Gluten'));
      await tester.pump();
      await _openTaste(tester);
      expect(find.text('Ton profil gourmand'), findsOneWidget);
      expect(api.catalogReads, 1);

      await _back(tester);
      await tester.tap(find.text('Gluten'));
      await tester.pump();
      await _openTaste(tester, label: 'Continuer');
      expect(find.text('Ton profil gourmand'), findsNothing);
      expect(find.text('1 / 2'), findsOneWidget);
      expect(api.catalogReads, 2);
    });

    testWidgets('changement de régime : le swipe est rechargé', (tester) async {
      final api = _fakeApi();
      await _pump(tester, api);
      await _goTo(tester, 5);
      await _openTaste(tester);
      await _swipeAll(tester);
      await _back(tester);
      await _back(tester);
      await tester.tap(find.text('Omnivore'));
      await tester.pump();
      await _continue(tester);
      await _openTaste(tester);
      expect(find.text('1 / 2'), findsOneWidget);
      expect(api.catalogReads, 2);
    });

    testWidgets('« Recommencer » repropose les mêmes cartes', (tester) async {
      final api = _fakeApi();
      await _pump(tester, api);
      await _goTo(tester, 5);
      await _openTaste(tester);
      await _swipeAll(tester);
      await tester.tap(find.text('Recommencer'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text(_swipeHelp), findsOneWidget);
      expect(api.catalogReads, 1);
    });

    testWidgets('recettes impossibles à charger : « Réessayer »',
        (tester) async {
      final api = _fakeApi()..previews = () async => throw Exception('panne');
      await _pump(tester, api);
      await _goTo(tester, 5);
      await _openTaste(tester);
      expect(find.text('Impossible de charger les recettes.'), findsOneWidget);
      expect(_enabled(tester, _skip), isTrue);

      // Revenir sur l'étape réessaie aussi.
      await _back(tester);
      await _openTaste(tester);
      expect(api.catalogReads, 2);

      api.previews = () async => [_preview('a')];
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      expect(find.text('Impossible de charger les recettes.'), findsNothing);
      expect(find.text('1 / 1'), findsOneWidget);
    });

    testWidgets('aucune recette compatible : dit, et on peut terminer',
        (tester) async {
      final api = _fakeApi()..previews = () async => [];
      await _pump(tester, api);
      await _goTo(tester, 5);
      await _openTaste(tester);
      expect(find.text('Aucune recette à proposer pour le moment.'),
          findsOneWidget);
      await tester.tap(find.text(_skip));
      await tester.pumpAndSettle();
      expect(api.signups, hasLength(1));
      expect(api.savedTastes, isEmpty);
      expect(find.text('Page connexion'), findsOneWidget);
    });

    testWidgets('la réponse d\'anciens choix est ignorée', (tester) async {
      final answers = <Completer<List<RecipePreview>>>[];
      final api = _fakeApi()
        ..previews = () {
          answers.add(Completer());
          return answers.last.future;
        };
      await _pump(tester, api);
      await _goTo(tester, 5);
      await _openTaste(tester);
      await _back(tester);
      await tester.tap(find.text('Gluten'));
      await tester.pump();
      await _openTaste(tester, label: 'Continuer');

      answers[0].complete([_preview('vieille')]);
      await tester.pump();
      expect(find.byType(TasteSwipeDeck), findsNothing);
      answers[1].complete([_preview('bonne')]);
      await tester.pump();
      expect(find.text('Recette bonne'), findsOneWidget);
    });
  });

  group('envoi', () {
    testWidgets('tout rempli : données exactes, puis goûts enregistrés',
        (tester) async {
      final api = _fakeApi();
      await _pump(tester, api);
      await _goTo(tester, 2);
      await tester.tap(find.text('Femme'));
      await tester.tap(find.text('JJ/MM/AAAA'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('5'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('05/01/2000'), findsOneWidget);
      await tester.enterText(_field('Ex : 170'), '165');
      await tester.enterText(_field('Ex : 68'), ' 60.5 ');
      await tester.enterText(_field('Ex : 65'), '58,5');
      await _continue(tester);
      await tester.tap(find.text('Manger équilibré'));
      await tester.pump();
      await _continue(tester);
      await tester.tap(find.text('Végan'));
      await tester.pump();
      await _continue(tester);
      // L'ordre envoyé est celui des choix.
      await tester.tap(find.text('Soja'));
      await tester.tap(find.text('Gluten'));
      await tester.pump();
      await _openTaste(tester, label: 'Continuer');
      await _swipeAll(tester, tooltip: 'Coup de cœur, ajouter aux favoris');
      expect(
          find.text('2 recettes coup de cœur rejoindront tes favoris à ta '
              'première connexion.'),
          findsOneWidget);
      await tester.tap(find.text(_finish));
      await tester.pumpAndSettle();

      final signup = api.signups.single;
      expect(signup.email, 'ana@exemple.fr');
      expect(signup.password, ' motdepasse ');
      expect(signup.lastName, 'Martin');
      expect(signup.firstName, 'Ana');
      expect(signup.pseudo, 'ana_m');
      expect(signup.profile, {
        'regime': 'vegan',
        'objectif': 'eat_healthy',
        'genre': 'female',
        'date_naissance': '2000-01-05',
        'taille_cm': 165.0,
        'poids_kg': 60.5,
        'poids_cible_kg': 58.5,
        'allergies': 'soy,gluten',
      });

      final taste = api.savedTastes.single;
      expect(taste.email, 'ana@exemple.fr');
      expect(taste.userId, 'u1');
      expect(taste.source, 'onboarding');
      expect(taste.profile.votes.map((v) => v.verdict),
          [SwipeVerdict.superLike, SwipeVerdict.superLike]);
      expect(taste.profile.pendingFavoriteIds, {'a', 'b'});

      expect(find.text('Page connexion'), findsOneWidget);
      expect(find.byType(CreateAccountPage), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('champs facultatifs vides ou illisibles : absents de l\'envoi',
        (tester) async {
      final api = _fakeApi();
      await _pump(tester, api);
      await _goTo(tester, 2);
      await tester.enterText(_field('Ex : 68'), '60 kg');
      await _continue(tester);
      await tester.tap(find.text('Manger équilibré'));
      await tester.pump();
      await _continue(tester);
      await tester.tap(find.text('Végan'));
      await tester.pump();
      await _continue(tester);
      await _openTaste(tester);
      await tester.tap(find.text(_skip));
      await tester.pumpAndSettle();

      expect(api.signups.single.profile,
          {'regime': 'vegan', 'objectif': 'eat_healthy'});
      // Swipe passé : aucun goût à enregistrer.
      expect(api.savedTastes, isEmpty);
      expect(find.text('Page connexion'), findsOneWidget);
    });

    testWidgets('e-mail à confirmer : dit sur la page de connexion',
        (tester) async {
      final api = _fakeApi()..lastSignupNeedsEmailConfirmation = true;
      await _pump(tester, api);
      await _goTo(tester, 5);
      await _openTaste(tester);
      await tester.tap(find.text(_skip));
      await tester.pumpAndSettle();

      expect(find.text('Page connexion'), findsOneWidget);
      expect(
          find.text('Compte créé ! Confirme ton adresse avec le lien '
              'reçu par e-mail, puis connecte-toi.'),
          findsOneWidget);
      expect(tester.widget<SnackBar>(find.byType(SnackBar)).duration,
          const Duration(seconds: 8));
    });

    testWidgets('refus : message du serveur, goûts gardés, on peut réessayer',
        (tester) async {
      final api = _fakeApi()
        ..signupAnswer = () async => ApiResult.error('Un compte existe déjà.');
      await _pump(tester, api);
      await _goTo(tester, 5);
      await _openTaste(tester);
      await _swipeAll(tester);
      await tester.tap(find.text(_finish));
      await tester.pumpAndSettle();

      expect(find.text('Un compte existe déjà.'), findsOneWidget);
      expect(api.savedTastes, isEmpty);
      _expectStep(6);
      expect(find.text('Ton profil gourmand'), findsOneWidget);
      expect(_enabled(tester, _finish), isTrue);

      // Les étapes précédentes restent accessibles pour corriger.
      await _back(tester);
      _expectStep(5);
    });

    testWidgets('deux appuis avant que l\'écran change : une seule inscription',
        (tester) async {
      for (final label in [_skip, _finish]) {
        await tester.pumpWidget(const SizedBox());
        final answer = Completer<ApiResult<models.User>>();
        final api = _fakeApi()..signupAnswer = () => answer.future;
        await _pump(tester, api);
        await _goTo(tester, 5);
        await _openTaste(tester);
        if (label == _finish) await _swipeAll(tester);
        await tester.tap(find.text(label));
        await tester.tap(find.text(label));
        await tester.pump();
        expect(api.signups, hasLength(1));
        answer.complete(ApiResult.success(
            models.User(userId: 'u1', email: 'ana@exemple.fr')));
        await tester.pumpAndSettle();
        expect(find.text('Page connexion'), findsOneWidget);
      }
    });

    testWidgets('pendant l\'envoi, les boutons de fin sont inactifs',
        (tester) async {
      final answer = Completer<ApiResult<models.User>>();
      final api = _fakeApi()..signupAnswer = () => answer.future;
      await _pump(tester, api);
      await _goTo(tester, 5);
      await _openTaste(tester);
      await tester.tap(find.text(_skip));
      await tester.pump();
      expect(_enabled(tester, _skip), isFalse);
      await _swipeAll(tester);
      expect(_enabled(tester, _finish), isFalse);
      expect(api.signups, hasLength(1));

      answer.complete(ApiResult.error('Refusé.'));
      await tester.pumpAndSettle();
      expect(_enabled(tester, _finish), isTrue);
    });
  });

  group('page fermée', () {
    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    }

    testWidgets('avant la fin du délai : le pseudo n\'est pas vérifié',
        (tester) async {
      final api = _fakeApi();
      await _pump(tester, api);
      await _fillAccount(tester);
      await close(tester);
      expect(api.checkedPseudos, isEmpty);
    });

    // Comme dans l'app, sans contrôleur fourni : la page crée le sien et le
    // libère. Un minuteur oublié ferait échouer le test.
    testWidgets('la page libère le contrôleur qu\'elle a créé', (tester) async {
      setScreenSize(tester, _phone);
      await tester.pumpWidget(const MaterialApp(home: CreateAccountPage()));
      await tester.enterText(_field(_pseudo), 'ana_m');
      final field = tester.widget<TextField>(_field(_pseudo)).controller!;
      await tester.pumpWidget(const SizedBox());
      expect(() => field.addListener(() {}), throwsFlutterError);
    });

    testWidgets('pendant une vérification du pseudo, dans les deux cas',
        (tester) async {
      for (final delay in [_afterDebounce, Duration.zero]) {
        final answer = Completer<bool>();
        final api = _fakeApi()..pseudoFree = (_) => answer.future;
        await _pump(tester, api);
        await _fillAccount(tester);
        await tester.pump(delay);
        await tester.tap(find.text('Continuer'));
        await tester.pump();
        expect(api.checkedPseudos, ['ana_m']);
        await close(tester);
        answer.complete(true);
        await close(tester);
      }
    });

    testWidgets('pendant le chargement des cartes, réussi ou non',
        (tester) async {
      for (final fails in [false, true]) {
        final answer = Completer<List<RecipePreview>>();
        await _pump(tester, _fakeApi()..previews = () => answer.future);
        await _goTo(tester, 5);
        await _openTaste(tester);
        await close(tester);
        if (fails) {
          answer.completeError(Exception('panne'));
        } else {
          answer.complete([_preview('a')]);
        }
        await close(tester);
      }
    });

    testWidgets('pendant l\'envoi : les goûts sont quand même enregistrés',
        (tester) async {
      final answer = Completer<ApiResult<models.User>>();
      final api = _fakeApi()..signupAnswer = () => answer.future;
      await _pump(tester, api);
      await _goTo(tester, 5);
      await _openTaste(tester);
      await _swipeAll(tester);
      await tester.tap(find.text(_finish));
      await tester.pump();
      await close(tester);
      answer.complete(ApiResult.success(
          models.User(userId: 'u1', email: 'ana@exemple.fr')));
      await close(tester);
      expect(api.savedTastes.single.email, 'ana@exemple.fr');
      expect(api.savedTastes.single.userId, 'u1');
    });
  });
}

/// Contenu des champs de l'étape affichée, dans l'ordre de la page.
List<String> _texts(WidgetTester tester) => [
      for (final field in tester.widgetList<TextField>(find.byType(TextField)))
        field.controller!.text,
    ];
