import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:eco_diet_v0/models/public_profile.dart';
import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/models/recipe_draft.dart';
import 'package:eco_diet_v0/pages/publish_recipe/publish_recipe_controller.dart';
import 'package:eco_diet_v0/pages/publish_recipe/publish_recipe_options.dart';
import 'package:eco_diet_v0/rules/carbon_calculator.dart';
import 'package:eco_diet_v0/rules/draft_ingredients.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/recipe_publisher.dart';
import 'package:eco_diet_v0/services/social_service.dart';
import 'package:eco_diet_v0/utils/text_labels.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fausse API : seules les méthodes utilisées par le formulaire sont simulées.
class _FakeApi implements EcoDietApi {
  _FakeApi({this.publisher, this.profile, this.previews});

  final _FakePublisher? publisher;
  final Future<PublicProfile?> Function()? profile;
  final Future<List<RecipePreview>> Function()? previews;
  int cacheInvalidations = 0;

  @override
  RecipePublisher? get recipePublisher => publisher;

  @override
  SocialService? get social =>
      profile == null ? null : _FakeSocialService(profile!);

  @override
  Future<List<RecipePreview>> getAllRecipePreviews() async =>
      await previews?.call() ?? [];

  @override
  void invalidateCatalogCache() => cacheInvalidations++;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakeSocialService implements SocialService {
  _FakeSocialService(this.profile);

  final Future<PublicProfile?> Function() profile;

  @override
  Future<PublicProfile?> myProfile() => profile();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakePublisher implements RecipePublisher {
  final drafts = <RecipeDraft>[];
  var answer = Completer<String>();

  @override
  Future<String> publish(RecipeDraft draft) {
    drafts.add(draft);
    return answer.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final _photo = Uint8List.fromList([1, 2, 3]);

/// Remplit tout ce qui est obligatoire.
void _fillAll(PublishRecipeController c) {
  c.setPhoto(_photo);
  c.titleField.text = ' Curry ';
  c.durationField.text = '30';
  c.toggleDishType(5);
  c.toggleDiet(3);
  c.ingredients.single.quantity.text = '200';
  c.ingredients.single.name.text = 'lentilles';
  c.stepFields.single.text = 'Cuire';
}

void main() {
  setUpAll(() => CarbonCalculator.instance = CarbonCalculator.fromJson(
      jsonDecode(File('assets/data/carbone.json').readAsStringSync())
          as Map<String, dynamic>));
  tearDownAll(() => CarbonCalculator.instance = CarbonCalculator.empty());

  test('chaque choix porte le numéro de la base', () {
    final sql = File('supabase/seed.sql').readAsStringSync();
    Map<int, String> table(String name, String Function(String) label) {
      final rows = RegExp('insert into $name [^;]*;').firstMatch(sql)![0]!;
      return {
        for (final row in RegExp(r"\((\d+), '([^']+)'\)").allMatches(rows))
          int.parse(row[1]!): label(row[2]!),
      };
    }

    Map<int, String> choices(List<(int, String)> list) =>
        {for (final (id, label) in list) id: label};

    expect(
        choices(allergenChoices), table('dim_allergene', allergenDisplayLabel));
    expect(choices(dishTypeChoices), table('dim_type_plat', typeDisplayLabel));
    expect(choices(occasionChoices), table('dim_occasion', tagDisplayLabel));
    // Le formulaire nomme autrement les deux régimes avec viande ou poisson.
    const names = {
      'carnivore': 'Avec viande',
      'pescetarian': 'Avec poisson, sans viande',
    };
    expect(choices(dietChoices),
        table('dim_regime', (raw) => names[raw] ?? dietDisplayLabel(raw)));
  });

  test('champs manquants, dans l\'ordre de la page', () {
    final c = PublishRecipeController(api: _FakeApi());
    c.portionsField.text = '0';
    expect(c.missing, [
      'la photo',
      'le titre',
      'la durée',
      'les portions (de 1 à 50)',
      'le type de plat',
      'le régime',
      'un ingrédient',
      'une étape',
    ]);
    c.setPortions(2);
    _fillAll(c);
    expect(c.missing, isEmpty);
    c.dispose();
  });

  test('quantité demandée, sauf pour un ingrédient sans effet', () {
    final c = PublishRecipeController(api: _FakeApi());
    _fillAll(c);
    c.addIngredient();
    c.addIngredient();
    c.addIngredient();
    c.ingredients[1].name.text = 'sel';
    c.ingredients[2].name.text = 'tomate';
    c.ingredients[3].quantity.text = '3'; // ligne sans nom : ignorée
    expect(c.missing, ['la quantité de « tomate »']);
    expect(c.lines, ['200 g de lentilles', 'sel', 'tomate']);
    expect(c.ingredients.map((i) => i.status), [
      LineStatus.recognized,
      LineStatus.negligible,
      LineStatus.recognized,
      null,
    ]);
    c.dispose();
  });

  test('durée et portions : limites et boutons − / +', () {
    final c = PublishRecipeController(api: _FakeApi());
    for (final (text, value) in [
      ('', null),
      ('0', null),
      ('1', 1),
      (' 1440 ', 1440),
      ('1441', null),
      ('1h', null),
    ]) {
      c.durationField.text = text;
      expect(c.durationMinutes, value, reason: '« $text »');
    }
    expect((c.fewerPortions, c.portions, c.morePortions), (3, 4, 5));
    for (final (text, fewer, value, more) in [
      ('', null, null, 4),
      ('1', null, 1, 2),
      ('50', 49, 50, null),
      ('60', 59, null, null),
    ]) {
      c.portionsField.text = text;
      expect(
          (c.fewerPortions, c.portions, c.morePortions), (fewer, value, more),
          reason: '« $text »');
    }
    c.dispose();
  });

  test('type et régime : un seul choix ; allergènes : plusieurs', () {
    final c = PublishRecipeController(api: _FakeApi());
    c.toggleDishType(5);
    c.toggleDishType(2);
    c.toggleDiet(3);
    c.toggleDiet(3);
    expect((c.dishTypeId, c.dietId), (2, null));
    c.toggleAllergen(5);
    c.toggleAllergen(12);
    c.toggleAllergen(5);
    c.toggleOccasion(9);
    expect(c.allergens, {12});
    expect(c.occasions, {9});
    c.dispose();
  });

  test('chaque action prévient la page', () {
    final c = PublishRecipeController(api: _FakeApi());
    var changes = 0;
    c.addListener(() => changes++);
    for (final action in <void Function()>[
      c.fieldChanged,
      () => c.setPortions(6),
      () => c.toggleDishType(5),
      () => c.toggleDiet(3),
      () => c.toggleAllergen(5),
      () => c.toggleOccasion(9),
      c.addIngredient,
      () => c.setUnit(c.ingredients.first, IngredientUnit.piece),
      () => c.removeIngredient(c.ingredients.first),
      c.addStep,
      () => c.removeStep(c.stepFields.first),
      () => c.setPhoto(_photo),
      c.photoUnreadable,
    ]) {
      final before = changes;
      action();
      expect(changes, before + 1);
    }
    expect(c.ingredients, hasLength(1));
    expect(c.ingredients.single.unit, IngredientUnit.gram);
    expect(c.stepFields, hasLength(1));
    c.dispose();
  });

  test('photo illisible : message, photo précédente gardée', () {
    final c = PublishRecipeController(api: _FakeApi());
    c.setPhoto(_photo);
    c.photoUnreadable();
    expect(c.photo, _photo);
    expect(c.error, 'Impossible d\'ouvrir cette photo.');
    c.setPhoto(_photo);
    expect(c.error, isNull);
    c.dispose();
  });

  test('chargement : suggestions et pseudo, chacun sans l\'autre', () async {
    const marie = PublicProfile(userId: 'u', pseudo: 'marie');
    final recipe = RecipePreview(
        recipeId: 'r',
        title: 'Salade',
        photo: '',
        durationMinutes: 10,
        dishTypeLabel: 'entrée',
        ingredients: const ['2 tomates']);

    final noSuggestions = PublishRecipeController(
        api: _FakeApi(
            previews: () async => throw Exception('panne'),
            profile: () async => marie));
    await noSuggestions.load();
    expect(noSuggestions.suggestions, isEmpty);
    expect(noSuggestions.pseudo, 'marie');
    noSuggestions.dispose();

    final noPseudo = PublishRecipeController(
        api: _FakeApi(
            previews: () async => [recipe],
            profile: () async => throw const SocialException('indisponible')));
    await noPseudo.load();
    expect(noPseudo.suggestions, ['tomates']);
    expect(noPseudo.pseudo, isNull);
    expect(noPseudo.error, isNull);
    noPseudo.dispose();
  });

  test('publier : incomplet, sans compte, envoyé', () async {
    final incomplete =
        PublishRecipeController(api: _FakeApi(publisher: _FakePublisher()));
    expect(await incomplete.publish(), isNull);
    expect((incomplete.tried, incomplete.error), (true, null));
    incomplete.dispose();

    final signedOut = PublishRecipeController(api: _FakeApi());
    _fillAll(signedOut);
    expect(await signedOut.publish(), isNull);
    expect((signedOut.tried, signedOut.isSending), (false, false));
    expect(signedOut.error, 'Connecte-toi pour publier une recette.');
    signedOut.dispose();

    final publisher = _FakePublisher();
    final api = _FakeApi(publisher: publisher);
    final c = PublishRecipeController(api: api);
    _fillAll(c);
    final sending = c.publish();
    expect(c.isSending, isTrue);
    // Saisie modifiée pendant l'envoi : la fiche garde le titre envoyé.
    c.titleField.text = 'Autre titre';
    publisher.answer.complete('r42');
    expect(await sending, (id: 'r42', title: 'Curry'));
    expect(publisher.drafts.single.title, 'Curry');
    expect(api.cacheInvalidations, 1);
    expect(c.isSending, isFalse);
    c.dispose();
  });

  test('second envoi ignoré tant que le premier est en cours', () async {
    final publisher = _FakePublisher();
    final c = PublishRecipeController(api: _FakeApi(publisher: publisher));
    _fillAll(c);
    final first = c.publish();
    expect(await c.publish(), isNull);
    expect((c.isSending, c.error), (true, null));
    publisher.answer.complete('r42');
    expect((await first)?.id, 'r42');
    expect(publisher.drafts, hasLength(1));
    c.dispose();
  });

  test('ligne déjà retirée, ou dernière : rien ne change', () {
    final c = PublishRecipeController(api: _FakeApi());
    c.addIngredient();
    c.addIngredient();
    c.addStep();
    c.addStep();
    final (input, field) = (c.ingredients[0], c.stepFields[0]);
    for (var i = 0; i < 2; i++) {
      c.removeIngredient(input);
      c.removeStep(field);
    }
    expect(c.ingredients, hasLength(2));
    expect(c.stepFields, hasLength(2));

    c.ingredients.forEach(c.removeIngredient);
    c.stepFields.forEach(c.removeStep);
    expect(c.ingredients, hasLength(1));
    expect(c.stepFields, hasLength(1));
    c.dispose();
  });

  test('refus du serveur : message, puis nouvel essai possible', () async {
    final publisher = _FakePublisher();
    final api = _FakeApi(publisher: publisher);
    final c = PublishRecipeController(api: api);
    _fillAll(c);
    publisher.answer.completeError(const PublishException('Refusé.'));
    expect(await c.publish(), isNull);
    expect((c.error, c.isSending), ('Refusé.', false));
    expect(api.cacheInvalidations, 0);

    publisher.answer = Completer()..complete('r1');
    expect((await c.publish())?.id, 'r1');
    expect(c.error, isNull);
    c.dispose();
  });

  test('page fermée pendant un chargement, un envoi ou un choix de photo',
      () async {
    final previews = Completer<List<RecipePreview>>();
    final profile = Completer<PublicProfile?>();
    final publisher = _FakePublisher();
    final api = _FakeApi(
        publisher: publisher,
        previews: () => previews.future,
        profile: () => profile.future);
    final c = PublishRecipeController(api: api);
    final loading = c.load();
    _fillAll(c);
    final sending = c.publish();
    c.dispose();

    previews.complete([]);
    profile.complete(const PublicProfile(userId: 'u', pseudo: 'marie'));
    publisher.answer.complete('r42');
    await loading;
    await sending;
    c.setPhoto(_photo);
    c.photoUnreadable();
    // La recette est bien partie : le catalogue doit être relu.
    expect(api.cacheInvalidations, 1);
  });

  test('champs libérés avec la page et avec leur ligne', () {
    final c = PublishRecipeController(api: _FakeApi());
    c.addIngredient();
    c.addStep();
    final (row, removedRow) = (c.ingredients[0], c.ingredients[1]);
    final (step, removedStep) = (c.stepFields[0], c.stepFields[1]);
    c.removeIngredient(removedRow);
    c.removeStep(removedStep);
    expect(() => removedRow.name.addListener(() {}), throwsFlutterError);
    expect(() => removedStep.addListener(() {}), throwsFlutterError);
    expect(() => row.name.addListener(() {}), returnsNormally);

    c.dispose();
    for (final field in [
      c.titleField,
      c.durationField,
      c.portionsField,
      row.quantity,
      row.name,
      row.focus,
      step,
    ]) {
      expect(() => field.addListener(() {}), throwsFlutterError);
    }
  });
}
