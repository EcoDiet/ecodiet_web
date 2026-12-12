import 'dart:async';

import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/models/taste_profile.dart';
import 'package:eco_diet_v0/models/user.dart' as models;
import 'package:eco_diet_v0/pages/create_account/create_account_controller.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:flutter/widgets.dart' show TextSelection;
import 'package:flutter_test/flutter_test.dart';

/// Fausse API : seules les méthodes utilisées par l'inscription sont simulées.
class _FakeApi implements EcoDietApi {
  Future<bool> Function(String pseudo) pseudoFree = (_) async => true;
  Future<List<RecipePreview>> Function() previews = () async => [_preview];
  Future<ApiResult<models.User>> Function() signupAnswer = () async =>
      ApiResult.success(models.User(userId: 'u1', email: 'ana@exemple.fr'));

  @override
  bool lastSignupNeedsEmailConfirmation = false;

  final checkedPseudos = <String>[];
  final signups =
      <({String? lastName, String? pseudo, Map<String, dynamic>? profile})>[];
  final tasteEmails = <String?>[];
  int catalogReads = 0;

  @override
  bool get isLoggedIn => false;

  @override
  Future<bool> isPseudoAvailable(String pseudo) {
    checkedPseudos.add(pseudo);
    return pseudoFree(pseudo);
  }

  @override
  Future<List<RecipePreview>> getAllRecipePreviews() {
    catalogReads++;
    return previews();
  }

  @override
  Future<ApiResult<models.User>> register({
    required String email,
    required String password,
    String? lastName,
    String? firstName,
    String? pseudo,
    Map<String, dynamic>? profile,
  }) {
    signups.add((lastName: lastName, pseudo: pseudo, profile: profile));
    return signupAnswer();
  }

  @override
  Future<TasteProfile> saveTasteProfile(TasteProfile profile,
      {String? email, String? userId, String source = 'swipe'}) async {
    tasteEmails.add(email);
    return profile;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final _preview = RecipePreview(
  recipeId: 'a',
  title: 'Recette a',
  photo: '',
  durationMinutes: 20,
  timeBinId: 0,
  ingredients: const ['tomate'],
);

const _votes = [SwipeVote('a', SwipeVerdict.like)];

/// Contrôleur libéré à la fin du test.
CreateAccountController _controller(_FakeApi api) {
  final c = CreateAccountController(api: api);
  addTearDown(c.dispose);
  return c;
}

/// Remplit l'étape 1.
void _fillAccount(CreateAccountController c) {
  c.firstNameField.text = 'Ana';
  c.lastNameField.text = 'Martin';
  c.emailField.text = ' ana@exemple.fr ';
  c.pseudoField.text = 'ana_m';
  c.passwordField.text = 'motdepasse';
  c.confirmField.text = 'motdepasse';
}

/// Laisse arriver les réponses déjà prêtes de la fausse API.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('étape 1 : mots de passe différents, puis tout bon', () async {
    final api = _FakeApi();
    final c = _controller(api);
    _fillAccount(c);
    c.confirmField.text = 'autrechose';
    expect(await c.checkAccount(), 'Les mots de passe ne correspondent pas.');
    expect(api.checkedPseudos, isEmpty);

    c.confirmField.text = 'motdepasse';
    expect(await c.checkAccount(), isNull);
    expect(c.isPseudoAvailable, isTrue);
    expect(api.checkedPseudos, ['ana_m']);
  });

  test('étape 1 : pseudo pris', () async {
    final c = _controller(_FakeApi()..pseudoFree = (_) async => false);
    _fillAccount(c);
    expect(await c.checkAccount(), 'Ce pseudo est déjà pris.');
    expect(c.isPseudoAvailable, isFalse);
  });

  testWidgets('pseudo : vérifié 450 ms après la dernière frappe',
      (tester) async {
    final answer = Completer<bool>();
    final api = _FakeApi()..pseudoFree = (_) => answer.future;
    final c = _controller(api);
    _fillAccount(c);
    await tester.pump(const Duration(milliseconds: 449));
    expect(c.isCheckingPseudo, isFalse);
    await tester.pump(const Duration(milliseconds: 1));
    expect(c.isCheckingPseudo, isTrue);
    expect(await c.checkAccount(),
        'Vérification en cours, réessaie dans un instant.');

    answer.complete(true);
    await tester.pump();
    expect((c.isCheckingPseudo, c.isPseudoAvailable), (false, true));

    c.pseudoField.clear();
    expect((c.isCheckingPseudo, c.isPseudoAvailable), (false, null));
  });

  testWidgets('pseudo : la réponse lente d\'un ancien pseudo est ignorée',
      (tester) async {
    final answers = <String, Completer<bool>>{};
    final api = _FakeApi()
      ..pseudoFree = (pseudo) => (answers[pseudo] = Completer()).future;
    final c = _controller(api);
    c.pseudoField.text = 'premier';
    await tester.pump(const Duration(milliseconds: 450));
    c.pseudoField.text = 'second';
    expect((c.isCheckingPseudo, c.isPseudoAvailable), (false, null));
    await tester.pump(const Duration(milliseconds: 450));

    answers['premier']!.complete(true);
    await tester.pump();
    expect((c.isCheckingPseudo, c.isPseudoAvailable), (true, null));
    answers['second']!.complete(false);
    await tester.pump();
    expect((c.isCheckingPseudo, c.isPseudoAvailable), (false, false));
  });

  testWidgets('pseudo : changé pendant « Continuer », on ne continue pas',
      (tester) async {
    final answer = Completer<bool>();
    final c = _controller(_FakeApi()..pseudoFree = (_) => answer.future);
    _fillAccount(c);
    final check = c.checkAccount();
    c.pseudoField.text = 'autre';
    answer.complete(true);
    expect(await check, 'Vérification en cours, réessaie dans un instant.');
    expect(c.isPseudoAvailable, isNull);
    await tester.pump(const Duration(milliseconds: 450));
  });

  testWidgets('pseudo : déplacer le curseur ne relance pas la vérification',
      (tester) async {
    final api = _FakeApi();
    final c = _controller(api);
    c.pseudoField.text = 'ana_m';
    await tester.pump(const Duration(milliseconds: 450));
    c.pseudoField.selection = const TextSelection.collapsed(offset: 2);
    expect(c.isPseudoAvailable, isTrue);
    await tester.pump(const Duration(milliseconds: 450));
    expect(api.checkedPseudos, ['ana_m']);
  });

  testWidgets(
      'pseudo : « Continuer » avant le délai ne le vérifie qu\'une fois',
      (tester) async {
    final api = _FakeApi();
    final c = _controller(api);
    _fillAccount(c);
    expect(await c.checkAccount(), isNull);
    await tester.pump(const Duration(milliseconds: 450));
    expect(api.checkedPseudos, ['ana_m']);
  });

  test('pseudo : deux « Continuer » de suite attendent la même vérification',
      () async {
    final answer = Completer<bool>();
    final api = _FakeApi()..pseudoFree = (_) => answer.future;
    final c = _controller(api);
    _fillAccount(c);
    final checks = [c.checkAccount(), c.checkAccount()];
    answer.complete(true);
    expect(await Future.wait(checks), [null, null]);
    expect(api.checkedPseudos, ['ana_m']);
  });

  testWidgets('pseudo : vidé pendant la vérification, la réponse est ignorée',
      (tester) async {
    final answer = Completer<bool>();
    final c = _controller(_FakeApi()..pseudoFree = (_) => answer.future);
    c.pseudoField.text = 'ana_m';
    await tester.pump(const Duration(milliseconds: 450));
    c.pseudoField.clear();
    answer.complete(true);
    await tester.pump();
    expect((c.isCheckingPseudo, c.isPseudoAvailable), (false, null));
  });

  test('pseudo : même règle de format que la page profil', () async {
    final api = _FakeApi();
    final c = _controller(api);
    _fillAccount(c);
    expect(c.pseudoError, isNull);
    c.pseudoField.text = 'ana m';
    expect(
        c.pseudoError,
        'Lettres sans accent, chiffres, point ou tiret bas, sans '
        'espace.');
    expect(
        await c.checkAccount(),
        'Pseudo : lettres sans accent, chiffres, point ou tiret bas, sans '
        'espace.');
    c.pseudoField.clear();
    expect(c.pseudoError, isNull);
    expect(await c.checkAccount(), 'Le pseudo est requis.');
    expect(api.checkedPseudos, isEmpty);
  });

  test('allergies : cochées, décochées, en lecture seule pour la page', () {
    final c = _controller(_FakeApi());
    c.toggleAllergy('gluten');
    c.toggleAllergy('soy');
    c.toggleAllergy('gluten');
    expect(c.allergies, {'soy'});
    expect(() => c.allergies.add('nuts'), throwsUnsupportedError);
  });

  test('swipe : gardé si les choix sont les mêmes, quel que soit leur ordre',
      () async {
    final api = _FakeApi();
    final c = _controller(api);
    c.setDiet('omnivore');
    c.toggleAllergy('gluten');
    c.toggleAllergy('soy');
    c.goToStep(CreateAccountController.tasteStep);
    expect(c.swipeDeck, isNull);
    await _settle();
    expect(c.swipeDeck!.map((r) => r.id), ['a']);
    c.finishSwipe(_votes);

    c.goToStep(4);
    c.toggleAllergy('gluten');
    c.toggleAllergy('gluten');
    c.goToStep(CreateAccountController.tasteStep);
    await _settle();
    expect(c.swipeVotes, _votes);
    expect(api.catalogReads, 1);

    c.setDiet('flexitarian');
    c.goToStep(CreateAccountController.tasteStep);
    expect((c.swipeDeck, c.swipeVotes), (null, null));
    await _settle();
    expect(c.swipeDeck, hasLength(1));
    expect(api.catalogReads, 2);
  });

  test('swipe : recommencer change de pile sans relire les recettes', () async {
    final api = _FakeApi();
    final c = _controller(api);
    c.goToStep(CreateAccountController.tasteStep);
    await _settle();
    final before = c.swipeGeneration;
    c.finishSwipe(_votes);
    c.restartSwipe();
    expect(c.swipeVotes, isNull);
    expect(c.swipeGeneration, before + 1);
    expect(api.catalogReads, 1);
  });

  test('swipe : panne, puis nouvel essai', () async {
    final api = _FakeApi()..previews = () async => throw Exception('panne');
    final c = _controller(api);
    c.goToStep(CreateAccountController.tasteStep);
    await _settle();
    expect(c.swipeError, 'Impossible de charger les recettes.');

    api.previews = () async => [];
    await c.retrySwipeDeck();
    expect(c.swipeError, 'Aucune recette à proposer pour le moment.');

    api.previews = () async => [_preview];
    await c.retrySwipeDeck();
    expect(c.swipeError, isNull);
    expect(c.swipeDeck, hasLength(1));
  });

  test('envoi : seules les réponses données partent', () async {
    final api = _FakeApi();
    final c = _controller(api);
    _fillAccount(c);
    c.lastNameField.text = '  ';
    expect(await c.register(), (error: null, needsEmailConfirmation: false));
    final signup = api.signups.single;
    expect((signup.lastName, signup.pseudo), (null, 'ana_m'));
    expect(signup.profile, isEmpty);
    expect(api.tasteEmails, isEmpty);
  });

  test('envoi : poids avec une virgule ou un point', () async {
    final api = _FakeApi();
    final c = _controller(api);
    c.weightField.text = ' 60,5 ';
    c.targetWeightField.text = '58.2';
    await c.register();
    expect(
        api.signups.single.profile, {'poids_kg': 60.5, 'poids_cible_kg': 58.2});
  });

  test('envoi : un second appel pendant le premier est ignoré', () async {
    final answer = Completer<ApiResult<models.User>>();
    final api = _FakeApi()..signupAnswer = () => answer.future;
    final c = _controller(api);
    final first = c.register();
    expect(await c.register(), isNull);
    expect(c.isSending, isTrue);
    answer.complete(ApiResult.error('Refusé.'));
    expect((await first)?.error, 'Refusé.');
    expect(api.signups, hasLength(1));

    // Après un refus, on peut réessayer.
    api.signupAnswer = () async => ApiResult.error('Refusé.');
    await c.register();
    expect(api.signups, hasLength(2));
  });

  test('envoi refusé : le pseudo est vérifié à nouveau', () async {
    final api = _FakeApi()
      ..signupAnswer = () async => ApiResult.error('Refusé.');
    final c = _controller(api);
    _fillAccount(c);
    expect(await c.checkAccount(), isNull);

    // Pris par quelqu'un d'autre entre-temps.
    api.pseudoFree = (_) async => false;
    await c.register();
    expect(c.isPseudoAvailable, isNull);
    expect(await c.checkAccount(), 'Ce pseudo est déjà pris.');
  });

  test('envoi : date sur quatre, deux et deux chiffres', () async {
    final api = _FakeApi();
    final c = _controller(api);
    c.setBirthDate(DateTime(1987, 3, 9));
    await c.register();
    expect(api.signups.single.profile, {'date_naissance': '1987-03-09'});
  });

  test('envoi : e-mail à confirmer, dit seulement après une réussite',
      () async {
    final api = _FakeApi()..lastSignupNeedsEmailConfirmation = true;
    final c = _controller(api);
    expect(await c.register(), (error: null, needsEmailConfirmation: true));

    api.signupAnswer = () async => ApiResult.error('Refusé.');
    expect(
        await c.register(), (error: 'Refusé.', needsEmailConfirmation: false));
    expect(c.isSending, isFalse);
  });

  test('libéré pendant l\'envoi : goûts enregistrés, plus aucun signal',
      () async {
    final answer = Completer<ApiResult<models.User>>();
    final api = _FakeApi()..signupAnswer = () => answer.future;
    final c = CreateAccountController(api: api);
    _fillAccount(c);
    c.goToStep(CreateAccountController.tasteStep);
    await _settle();
    c.finishSwipe(_votes);
    var signals = 0;
    c.addListener(() => signals++);
    final sending = c.register();
    expect((c.isSending, signals), (true, 1));

    c.dispose();
    answer.complete(
        ApiResult.success(models.User(userId: 'u1', email: 'ana@exemple.fr')));
    await sending;
    expect(api.tasteEmails, ['ana@exemple.fr']);
    expect(signals, 1);
  });
}
