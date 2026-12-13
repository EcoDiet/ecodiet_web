import 'dart:async';

import 'package:eco_diet_v0/pages/recipe_infos/recipe_content.dart';
import 'package:eco_diet_v0/pages/recipe_infos/recipe_infos_controller.dart';
import 'package:eco_diet_v0/services/favorites_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_recipe_api.dart';

void main() {
  setUp(() => FavoritesService().clear());
  tearDown(() => FavoritesService().clear());

  RecipeInfosController controller(FakeRecipeApi api, {String? id = 'r1'}) {
    final c = RecipeInfosController(recipeId: id, api: api);
    addTearDown(c.dispose);
    return c;
  }

  group('chargement', () {
    test('la recette, les dossiers et les favoris du compte', () async {
      final api = FakeRecipeApi(recipe: fakeRecipe())
        ..addFolder(1, 'Apéros')
        ..favorites = {'r1'};
      final c = controller(api);
      expect(c.isLoading, isTrue);
      await c.load();
      expect(c.isLoading, isFalse);
      expect(c.content!.title, 'Nouilles sautées');
      expect(c.folders.single.label, 'Apéros');
      expect(c.isFavorite, isTrue);
    });

    test('recette illisible : pas de contenu, puis réessayer', () async {
      final api = FakeRecipeApi();
      final c = controller(api);
      await c.load();
      expect((c.isLoading, c.content), (false, null));

      api.recipe = fakeRecipe();
      final states = <bool>[];
      c.addListener(() => states.add(c.isLoading));
      await c.load();
      expect(states, [true, false]);
      expect(c.content, isNotNull);
    });

    test('lecture qui lance une erreur : pas d attente sans fin', () async {
      final c = controller(FakeRecipeApi()..failRecipe = true);
      await c.load();
      expect((c.isLoading, c.content), (false, null));
    });

    test('connexion faite ailleurs : ses dossiers, lus une seule fois',
        () async {
      final api = FakeRecipeApi(recipe: fakeRecipe(), isLoggedIn: false)
        ..addFolder(1, 'Apéros');
      final c = controller(api);
      await c.load();
      expect((c.folders.length, c.isFavorite), (0, false));

      var changes = 0;
      c.addListener(() => changes++);
      api
        ..isLoggedIn = true
        ..favorites = {'r1'};
      await c.refreshAccount();
      expect((c.folders.single.label, c.isFavorite), ('Apéros', true));
      changes = 0;
      await c.refreshAccount();
      expect(changes, 0, reason: 'même compte : rien à relire');

      api
        ..isLoggedIn = false
        ..failFolders = true;
      await c.refreshAccount();
      expect(c.folders, isEmpty, reason: 'jamais ceux d un autre compte');
    });

    test('dossiers illisibles : la recette quand même', () async {
      final c =
          controller(FakeRecipeApi(recipe: fakeRecipe())..failFolders = true);
      await c.load();
      expect(c.content, isNotNull);
      expect(c.folders, isEmpty);
    });

    test('sans identifiant : rien à lire', () async {
      final api = FakeRecipeApi(recipe: fakeRecipe());
      final c = controller(api, id: null);
      await c.load();
      expect((c.isLoading, c.content, api.reads), (false, null, 0));
      expect(await c.toggleFavorite(), isFalse);
    });

    test('page fermée pendant la lecture : aucune erreur', () async {
      final c = RecipeInfosController(
          recipeId: 'r1', api: FakeRecipeApi(recipe: fakeRecipe()));
      final loading = c.load();
      c.dispose();
      await loading;
    });
  });

  group('favori', () {
    test('change tout de suite, puis s enregistre', () async {
      final api = FakeRecipeApi(recipe: fakeRecipe())..hold = Completer();
      final c = controller(api);
      await c.load();
      final saving = c.toggleFavorite();
      expect(c.isFavorite, isTrue);
      api.hold!.complete();
      expect(await saving, isTrue);
      expect(api.calls, ['fav r1']);
    });

    test('refusé : revient à l état d avant', () async {
      final c = controller(FakeRecipeApi(recipe: fakeRecipe())..saves = false);
      await c.load();
      expect(await c.toggleFavorite(), isFalse);
      expect(c.isFavorite, isFalse);
    });

    test('changé sur une autre page : la fiche suit', () async {
      FavoritesService().replaceAll({'r1'});
      final c = controller(FakeRecipeApi(recipe: fakeRecipe()));
      await c.load();
      var changes = 0;
      c.addListener(() => changes++);
      FavoritesService().replaceAll({'r1', 'r2'});
      expect(changes, 0, reason: 'une autre recette');
      FavoritesService().replaceAll({'r2'});
      expect((changes, c.isFavorite), (1, false));
    });
  });

  group('dossiers', () {
    test('ajout : accepté ou refusé', () async {
      final api = FakeRecipeApi(recipe: fakeRecipe())..addFolder(4, 'Apéros');
      final c = controller(api);
      await c.load();
      expect(await c.addToFolder(c.folders.single), isTrue);
      api.saves = false;
      expect(await c.addToFolder(c.folders.single), isFalse);
      expect(api.calls, ['add r1 to 4', 'add r1 to 4']);
    });

    test('création : le dossier apparaît, la recette dedans', () async {
      final api = FakeRecipeApi(recipe: fakeRecipe());
      final c = controller(api);
      await c.load();
      expect(await c.createFolder('Apéros', 0xFF2196F3), FolderCreation.done);
      expect(api.calls, ['create Apéros ff2196f3', 'add r1 to 1']);
      expect(c.folders.single.label, 'Apéros');
    });

    test('création refusée : rien de plus n est envoyé', () async {
      final api = FakeRecipeApi(recipe: fakeRecipe())..saves = false;
      final c = controller(api);
      await c.load();
      expect(
          await c.createFolder('Apéros', 0xFF2196F3), FolderCreation.refused);
      expect(api.calls, hasLength(1));
      expect(c.folders, isEmpty);
    });

    test('dossier créé, recette refusée : les deux sont dits', () async {
      final api = FakeRecipeApi(recipe: fakeRecipe())..addsToFolder = false;
      final c = controller(api);
      await c.load();
      expect(await c.createFolder('Apéros', 0xFF2196F3),
          FolderCreation.recipeNotAdded);
      expect(c.folders, hasLength(1));
    });
  });

  group('contenu', () {
    test('textes nettoyés, libellés en français', () {
      final content = RecipeContent(fakeRecipe(portions: 4));
      expect(content.category, 'Plat principal');
      expect(content.duration, '1h 15min');
      expect(content.difficulty, 'Difficile');
      expect(content.dishType, 'Plat principal');
      expect(content.diet, 'Végétarien');
      expect(content.occasion, 'Noël');
      expect(content.ingredients, [
        '200 g de nouilles',
        '2 carottes',
        '1,5 cuillère d\'huile d\'olive',
      ]);
      expect(content.utensils, ['wok', 'couteau']);
      expect(content.steps, ['Cuire les nouilles', 'Ajouter les légumes']);
      expect(content.portions, 4);
    });

    test('tous les allergènes, une fois chacun, sans libellé vide', () {
      final content = RecipeContent(fakeRecipe(allergens: [
        'gluten', 'fruits_a_coque', ' ', 'Fruits a coque', 'oeuf', //
      ]));
      expect(content.allergens, ['Gluten', 'Fruits à coque', 'Œuf']);
    });

    test('catégorie : le type, celui de la carte, puis le régime', () {
      String? category(String? type, String? diet, [String? fallback]) =>
          RecipeContent(fakeRecipe(dishType: type, diet: diet),
                  fallbackType: fallback)
              .category;
      expect(category('dessert', 'vegan', 'entree'), 'Dessert');
      expect(category(null, 'vegan', 'entree'), 'Entrée');
      expect(category(null, 'vegan'), 'Végan');
      expect(category('recette', 'vegan', 'entree'), 'Végan');
      expect(category(null, null), isNull);
    });

    test('recette presque vide : rien d inventé', () {
      final content = RecipeContent(fakeRecipe(
          allergens: [],
          ingredients: [],
          utensils: [],
          steps: '',
          occasions: [],
          diet: null,
          dishType: null));
      expect([
        ...content.allergens,
        ...content.ingredients,
        ...content.utensils,
        ...content.steps,
      ], isEmpty);
      expect('${content.dishType}${content.diet}${content.occasion}', isEmpty);
      expect((content.nutrition, content.carbon), (null, null));
    });
  });
}
