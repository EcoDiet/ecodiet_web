import 'dart:async';

import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/models/taste_profile.dart';
import 'package:eco_diet_v0/models/quiz.dart' as quiz_models;
import 'package:eco_diet_v0/models/user.dart' as models;
import 'package:eco_diet_v0/pages/home/home_controller.dart';
import 'package:eco_diet_v0/models/recipe_filters.dart';
import 'package:eco_diet_v0/pages/home/home_page.dart' show HomePage;
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/supabase_account.dart'
    show AccountException;
import 'package:eco_diet_v0/services/favorites_service.dart';
import 'package:eco_diet_v0/services/goal_fit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fausse API : seules les méthodes utilisées par l'accueil sont simulées.
class _FakeApi implements EcoDietApi {
  _FakeApi(this.previews, {this.failLoad = false});

  final List<RecipePreview> previews;
  final bool failLoad;
  bool loggedIn = false;
  bool syncSucceeds = false;
  int previewCalls = 0;
  int prefsCalls = 0;
  int catalogInvalidations = 0;
  final List<String> toggled = [];
  TasteProfile? taste;
  TasteProfile? savedTaste;
  models.UserPreferences prefs = const models.UserPreferences();

  /// Vrai si ni le serveur ni l'appareil ne donnent les préférences.
  bool failPrefs = false;

  /// Retient le catalogue (chargement lent).
  Completer<void>? heldCatalog;

  @override
  bool get isLoggedIn => loggedIn;
  models.User? user;
  @override
  models.User? get currentUser => user;

  @override
  Future<List<RecipePreview>> getAllRecipePreviews() async {
    previewCalls++;
    await heldCatalog?.future;
    if (failLoad) throw Exception('panne');
    return previews;
  }

  @override
  Future<Set<String>> getFavoriteIds() async => {};
  @override
  Future<List<quiz_models.Quiz>> getAllQuizzes() async =>
      [quiz_models.Quiz(quizId: 7, title: 'Saisons')];
  @override
  Future<List<Ingredient>> getAllIngredients() async => [];
  @override
  Future<models.UserPreferences> getUserPreferences() async {
    prefsCalls++;
    if (failPrefs) throw const AccountException('illisible');
    return prefs;
  }

  @override
  void invalidateCatalogCache() => catalogInvalidations++;

  @override
  Future<TasteProfile?> getTasteProfile() async => taste;
  @override
  Future<TasteProfile> saveTasteProfile(TasteProfile profile,
      {String? email, String? userId, String source = 'swipe'}) async {
    savedTaste = profile;
    taste = profile;
    return profile;
  }

  @override
  Future<bool> toggleFavorite(String recipeId, {bool? favorite}) async {
    toggled.add(recipeId);
    return syncSucceeds;
  }

  @override
  Future<UserGoal?> loadGoal({bool force = false}) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

RecipePreview _preview(int i,
        {String title = 'Recette',
        int durationMinutes = 20,
        String type = 'Plat principal'}) =>
    RecipePreview(
      recipeId: 'r$i',
      title: '$title $i',
      photo: '',
      durationMinutes: durationMinutes,
      timeBinId: 0,
      dishTypeLabel: type,
      dietLabel: 'vegetarian',
      ingredients: const ['tomate'],
    );

void main() {
  setUp(() {
    HomeController.invalidateCache();
    FavoritesService().clear();
  });

  test('charge les recettes, les quiz et pagine par 25', () async {
    final api = _FakeApi(List.generate(30, (i) => _preview(i)));
    final c = HomeController(api: api);

    await c.load();

    expect(c.isLoading, isFalse);
    expect(c.loadWarning, isNull);
    expect(c.filteredRecipeCount, 30);
    expect(c.visibleRecipes, hasLength(25));
    expect(c.totalRecipePages, 2);
    expect(c.canGoNext, isTrue);
    expect(c.quizzes.single.id, '7');

    c.goToPage(1);
    expect(c.visibleRecipes, hasLength(5));
    expect(c.canGoNext, isFalse);
  });

  test('la recherche filtre, masque les recommandations et revient page 1',
      () async {
    final c = HomeController(
      api: _FakeApi([
        ...List.generate(26, (i) => _preview(i)),
        _preview(99, title: 'Curry'),
      ]),
    );
    await c.load();
    c.goToPage(1);
    expect(c.recommendedRecipes, isNotEmpty);

    c.setSearchQuery('  CURRY ');

    expect(c.recipePage, 0);
    expect(c.visibleRecipes.map((r) => r.id), ['r99']);
    expect(c.recommendedRecipes, isEmpty);
  });

  test('le tri par temps décroissant est appliqué', () async {
    final c = HomeController(
      api: _FakeApi(
          [_preview(1, durationMinutes: 10), _preview(2, durationMinutes: 60)]),
    );
    await c.load();

    c.setSortMode(RecipeSortMode.durationDesc);

    expect(c.visibleRecipes.first.id, 'r2');
  });

  test('les filtres actifs sont comptés et appliqués', () async {
    final c = HomeController(
      api: _FakeApi(
          [_preview(1, durationMinutes: 10), _preview(2, durationMinutes: 90)]),
    );
    await c.load();

    c.applyFilters(RecipeFilters.empty()..maxTimeMinutes = 30);

    expect(c.activeFiltersCount, 1);
    expect(c.visibleRecipes.map((r) => r.id), ['r1']);
  });

  test('le compte avant validation ne change pas la liste affichée', () async {
    final c = HomeController(
      api: _FakeApi(
          [_preview(1, durationMinutes: 10), _preview(2, durationMinutes: 90)]),
    );
    await c.load();

    expect(c.countMatching(RecipeFilters.empty()..maxTimeMinutes = 30), 1);
    expect(c.countMatching(RecipeFilters.empty()), 2);
    expect(c.filteredRecipeCount, 2);
    expect(c.activeFiltersCount, 0);
  });

  test('les régimes des recettes sont proposés dans les filtres', () async {
    final c = HomeController(api: _FakeApi([_preview(1)]));
    await c.load();

    expect(c.dietOptions, containsAll(['Végétarien', 'Plat principal']));
  });

  test('un échec de chargement produit un avertissement', () async {
    final c = HomeController(api: _FakeApi([], failLoad: true));
    await c.load();

    expect(c.isLoading, isFalse);
    expect(c.hasRecipes, isFalse);
    expect(c.loadWarning, contains('pas pu être chargées'));
  });

  test('un seul cache du catalogue : celui de l\'API ; rafraîchir le vide',
      () async {
    final api = _FakeApi([_preview(1)]);
    await HomeController(api: api).load();
    await HomeController(api: api).load();
    // Le catalogue est toujours demandé à l'API (qui le garde en cache) ;
    // quiz et préférences sont gardés par l'accueil.
    expect(api.previewCalls, 2);
    expect(api.prefsCalls, 1);
    expect(api.catalogInvalidations, 0);

    await HomeController(api: api).load(forceRefresh: true);
    expect(api.catalogInvalidations, 1);
    expect(api.prefsCalls, 2);
  });

  test('le profil de goûts trie « Juste pour toi »', () async {
    final api = _FakeApi([
      _preview(1, type: 'Plat principal'),
      _preview(2, type: 'Dessert'),
    ])
      ..taste = const TasteProfile(weights: {'type:dessert': 1.0});
    final c = HomeController(api: api);

    await c.load();

    expect(c.hasTasteProfile, isTrue);
    expect(c.recommendedRecipes.first.id, 'r2');
  });

  test('allergie au lactose : recette au fromage écartée même sans étiquette',
      () async {
    final api = _FakeApi([
      RecipePreview(
        recipeId: 'mac',
        title: 'Mac and cheese',
        photo: '',
        durationMinutes: 15,
        timeBinId: 0,
        dishTypeLabel: 'Plat principal',
        dietLabel: 'vegetarian',
        ingredients: const ['300 g de macaroni', '150 g de cheddar'],
        allergens: const ['gluten'],
      ),
      _preview(2),
    ])
      ..prefs = const models.UserPreferences(allergies: {'lactose'});
    final c = HomeController(api: api);
    await c.load();

    expect(c.recommendedRecipes.map((r) => r.id), ['r2']);
    // La recette reste visible dans « Nos recettes » (navigation libre).
    expect(c.visibleRecipes.map((r) => r.id), contains('mac'));
  });

  test(
      'changement de compte : les allergies du compte précédent ne sont pas reprises du cache',
      () async {
    final mac = RecipePreview(
      recipeId: 'mac',
      title: 'Mac and cheese',
      photo: '',
      durationMinutes: 15,
      timeBinId: 0,
      dishTypeLabel: 'Plat principal',
      dietLabel: 'vegetarian',
      ingredients: const ['300 g de macaroni', '150 g de cheddar'],
    );
    final api = _FakeApi([mac, _preview(2)])
      ..loggedIn = true
      ..user = models.User(userId: 'a', email: 'a@b.fr')
      ..prefs = const models.UserPreferences(allergies: {'lactose'});
    await HomeController(api: api).load();

    // Déconnexion puis connexion d'un autre compte, sans allergie, dans les
    // 3 minutes du cache.
    api
      ..user = models.User(userId: 'b', email: 'b@b.fr')
      ..prefs = const models.UserPreferences();
    final c = HomeController(api: api);
    await c.load();

    expect(api.prefsCalls, 2);
    expect(c.recommendedRecipes.map((r) => r.id), contains('mac'));
  });

  test('allergies changées pendant un chargement lent : pas de vieux cache',
      () async {
    final held = Completer<void>();
    final api = _FakeApi([_preview(1)])..heldCatalog = held;
    final loading = HomeController(api: api).load();
    await pumpEventQueue();

    // Le profil enregistre une allergie et vide le cache.
    api.prefs = const models.UserPreferences(allergies: {'lactose'});
    HomeController.invalidateCache();
    api.heldCatalog = null;
    held.complete();
    await loading;

    await HomeController(api: api).load();
    expect(api.prefsCalls, 2, reason: 'préférences relues, pas reprises');
  });

  test('allergies illisibles : rien de recommandé, rien gardé en cache',
      () async {
    final api = _FakeApi([_preview(1), _preview(2)])
      ..loggedIn = true
      ..user = models.User(userId: 'a', email: 'a@b.fr')
      ..failPrefs = true;
    final c = HomeController(api: api);
    await c.load();

    expect(c.recommendationsUnavailable, isTrue);
    expect(c.recommendedRecipes, isEmpty);
    // Le catalogue et les quiz, eux, s'affichent comme d'habitude.
    expect(c.loadWarning, isNull);
    expect(c.visibleRecipes, hasLength(2));
    expect(c.quizzes, hasLength(1));

    // Lecture revenue : relue tout de suite, sans attendre la fin du cache.
    api.failPrefs = false;
    await c.load();
    expect(api.prefsCalls, 2);
    expect(c.recommendationsUnavailable, isFalse);
    expect(c.recommendedRecipes, hasLength(2));
  });

  test(
      'rechargement pendant un filtre de régime : les recommandations redeviennent complètes une fois le filtre retiré',
      () async {
    final vegan = RecipePreview(
      recipeId: 'vegan',
      title: 'Salade',
      photo: '',
      durationMinutes: 10,
      timeBinId: 0,
      dishTypeLabel: 'Plat principal',
      dietLabel: 'vegan',
      ingredients: const ['laitue'],
    );
    final c = HomeController(api: _FakeApi([vegan, _preview(2)]));
    await c.load();
    c.applyFilters(RecipeFilters.empty()..diets = {'Végan'});
    // Une note publiée relance le chargement, filtre toujours actif.
    await c.load(forceRefresh: true);
    c.applyFilters(RecipeFilters.empty());

    expect(c.recommendedRecipes.map((r) => r.id), ['vegan', 'r2']);
  });

  test('même compte : quiz et préférences restent en cache', () async {
    final api = _FakeApi([_preview(1)])
      ..loggedIn = true
      ..user = models.User(userId: 'a', email: 'a@b.fr');
    await HomeController(api: api).load();
    await HomeController(api: api).load();

    expect(api.prefsCalls, 1);
  });

  test('sans profil de goûts, l ordre des recommandations est inchangé',
      () async {
    final c = HomeController(
      api: _FakeApi([_preview(1), _preview(2, type: 'Dessert')]),
    );
    await c.load();

    expect(c.hasTasteProfile, isFalse);
    expect(c.recommendedRecipes.map((r) => r.id), ['r1', 'r2']);
  });

  test(
      'les coups de cœur de l inscription rejoignent les favoris une fois connecté',
      () async {
    final api = _FakeApi([_preview(1), _preview(2)])
      ..loggedIn = true
      ..syncSucceeds = true
      ..taste = const TasteProfile(
        weights: {'type:plat principal': 1.0},
        pendingFavoriteIds: {'r2'},
      );
    final c = HomeController(api: api);

    await c.load();

    expect(api.toggled, ['r2']);
    expect(FavoritesService().isFavorite('r2'), isTrue);
    expect(api.savedTaste!.pendingFavoriteIds, isEmpty);
    expect(api.savedTaste!.weights, {'type:plat principal': 1.0});
  });

  test('coup de cœur refusé par le serveur : ni affiché, ni perdu', () async {
    final api = _FakeApi([_preview(1), _preview(2)])
      ..loggedIn = true
      ..taste = const TasteProfile(
        weights: {'type:plat principal': 1.0},
        pendingFavoriteIds: {'r2'},
      );

    await HomeController(api: api).load();

    expect(api.toggled, ['r2']);
    expect(FavoritesService().isFavorite('r2'), isFalse);
    expect(api.savedTaste!.pendingFavoriteIds, {'r2'});
  });

  test('hors session, les coups de cœur restent en attente', () async {
    final api = _FakeApi([_preview(1)])
      ..taste = const TasteProfile(
        weights: {'type:plat principal': 1.0},
        pendingFavoriteIds: {'r1'},
      );
    await HomeController(api: api).load();

    expect(api.toggled, isEmpty);
    expect(api.savedTaste, isNull);
  });

  testWidgets('HomePage branchée sur le contrôleur : recherche avec délai',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final c = HomeController(
      api: _FakeApi([_preview(1, title: 'Curry'), _preview(2, title: 'Soupe')]),
    );
    await tester.pumpWidget(MaterialApp(home: HomePage(controller: c)));
    await tester.pumpAndSettle();

    expect(find.text('Nos recettes (2)'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'soupe');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Nos recettes (2)'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Nos recettes (1)'), findsOneWidget);
    expect(find.text('Soupe 2'), findsOneWidget);
    expect(find.text('Curry 1'), findsNothing);
  });

  testWidgets(
      'allergies illisibles : l\'accueil dit pourquoi rien n\'est '
      'recommandé, sauf pendant une recherche', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const message = 'Recommandations indisponibles : tes allergies n\'ont pas '
        'pu être chargées.';

    final api = _FakeApi([_preview(1), _preview(2)])..failPrefs = true;
    final c = HomeController(api: api);
    await tester.pumpWidget(MaterialApp(home: HomePage(controller: c)));
    await tester.pumpAndSettle();

    expect(find.text(message), findsOneWidget);
    expect(find.text('Juste pour toi'), findsNothing);
    expect(find.text('Nos recettes (2)'), findsOneWidget);

    // Une recherche cache les recommandations : le message aussi.
    c.setSearchQuery('recette');
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);

    c.setSearchQuery('');
    api.failPrefs = false;
    await c.load();
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);
    expect(find.text('Juste pour toi'), findsOneWidget);
  });

  testWidgets('Voir tout : mêmes cartes épurées, sans cœur', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final api = _FakeApi([_preview(1, title: 'Curry')]);
    final c = HomeController(api: api);
    await tester.pumpWidget(MaterialApp(home: HomePage(controller: c)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Voir tout'));
    await tester.pumpAndSettle();
    expect(find.text('Juste pour toi'), findsOneWidget);
    expect(find.text('Curry 1'), findsOneWidget);
    // Les favoris s'ajoutent depuis la fiche recette.
    expect(find.byTooltip('Ajouter aux favoris'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('un tri cache « Juste pour toi » : la liste triée passe en haut',
      () async {
    final c = HomeController(
      api: _FakeApi(
          [_preview(1, durationMinutes: 40), _preview(2, durationMinutes: 10)]),
    );
    await c.load();
    expect(c.recommendedRecipes, isNotEmpty);
    expect(c.isSorted, isFalse);

    c.setSortMode(RecipeSortMode.durationAsc);
    expect(c.isSorted, isTrue);
    expect(c.recommendedRecipes, isEmpty);
    expect(c.visibleRecipes.map((r) => r.id), ['r2', 'r1']);

    c.setSortMode(RecipeSortMode.relevance);
    expect(c.recommendedRecipes, isNotEmpty);
  });

  test('menu de tri : libellés clairs, sans Z-A ni « plus longues »', () {
    expect(sortMenuModes.first, RecipeSortMode.relevance);
    expect(sortMenuModes, isNot(contains(RecipeSortMode.titleDesc)));
    expect(sortMenuModes, isNot(contains(RecipeSortMode.durationDesc)));
    expect(RecipeSortMode.durationAsc.label, 'Plus rapides');
    expect(RecipeSortMode.carbonAsc.shortLabel, 'Carbone');
  });

  testWidgets('trier depuis le menu affiche la pastille, qui annule le tri',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final c = HomeController(
      api: _FakeApi(
          [_preview(1, durationMinutes: 40), _preview(2, durationMinutes: 10)]),
    );
    await tester.pumpWidget(MaterialApp(home: HomePage(controller: c)));
    await tester.pumpAndSettle();
    expect(find.text('Juste pour toi'), findsOneWidget);

    await tester.tap(find.byTooltip('Trier les recettes'));
    await tester.pumpAndSettle();
    expect(find.text('Trier par'), findsOneWidget);
    expect(find.text('De Z à A'), findsNothing);
    await tester.tap(find.text('Plus rapides'));
    await tester.pumpAndSettle();

    expect(c.sortMode, RecipeSortMode.durationAsc);
    expect(find.text('Juste pour toi'), findsNothing);
    final pill = find.bySemanticsLabel(
        'Trié par Plus rapides. Revenir au tri par pertinence');
    expect(pill, findsOneWidget);

    await tester.tap(pill);
    await tester.pumpAndSettle();
    expect(c.sortMode, RecipeSortMode.relevance);
    expect(find.text('Juste pour toi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('salutation avec le prénom une fois connecté', () {
    final api = _FakeApi([]);
    expect(HomeController(api: api).greeting, 'Bonjour 👋');
    api.user = models.User(email: 'ana@b.fr', firstName: ' Ana ');
    expect(HomeController(api: api).greeting, 'Bonjour Ana 👋');
  });
}
