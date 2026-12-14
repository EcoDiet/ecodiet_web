import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/pages/folder/folder_controller.dart';
import 'package:eco_diet_v0/pages/folder/folder_page.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/favorites_service.dart';
import 'package:eco_diet_v0/utils/text_labels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/screen.dart';

RecipePreview _r(String id, {int minutes = 20, String photo = ''}) =>
    RecipePreview(
        recipeId: id,
        title: 'Recette $id',
        photo: photo,
        durationMinutes: minutes,
        dishTypeLabel: 'dessert');

/// Fausse API : seules les méthodes utilisées par la page dossier sont simulées.
class _FakeApi implements EcoDietApi {
  // La page des dossiers n'existe que pour un compte connecté.
  @override
  bool get isLoggedIn => true;

  _FakeApi({this.failLoad = false, this.longTitles = false});

  final bool failLoad;
  final bool longTitles;
  final List<String> calls = [];

  /// Faux si le serveur refuse les envois.
  bool saves = true;

  @override
  Future<Set<String>> getFavoriteIds() async => {'f1', 'f2'};

  @override
  Future<List<RecipePreview>> getFavorites() async {
    calls.add('favorites');
    if (failLoad) throw Exception('panne');
    return [_r('f1'), _r('f2', minutes: 90)];
  }

  @override
  Future<List<RecipePreview>> getRecipesInFolder(int folderId) async {
    calls.add('folder $folderId');
    return [_r(longTitles ? 'au nom vraiment interminable' : 'd1')];
  }

  @override
  Future<bool> toggleFavorite(String recipeId, {required bool favorite}) async {
    calls.add('${favorite ? 'fav' : 'unfav'} $recipeId');
    return saves;
  }

  @override
  Future<bool> addRecipeToFolder(int folderId, String recipeId) async {
    calls.add('file $folderId $recipeId');
    return saves;
  }

  @override
  Future<bool> removeRecipeFromFolder(int folderId, String recipeId) async {
    calls.add('unfile $folderId $recipeId');
    return saves;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  test('libellés de compte', () {
    expect(recipeCountLong(0), 'Aucune recette');
    expect(recipeCountLong(1), '1 recette');
    expect(recipeCountLong(3), '3 recettes');
  });

  setUp(() => FavoritesService().clear());

  test('cartes : vrai type de plat et durée comme sur l accueil', () async {
    final c = FolderController(folderId: '7', api: _FakeApi());
    await c.load();
    final card = c.recipes.single;
    expect(typeDisplayLabel(card.category), 'Dessert');
    expect(card.duration, '20 min');
    expect(card.imageUrl, isNull);
  });

  test('favoris : retrait puis annulation, côté données et à sa place',
      () async {
    final api = _FakeApi();
    final c = FolderController(folderId: favoritesFolderId, api: api);
    expect(c.isLoading, isTrue);

    await c.load();
    expect(c.isLoading, isFalse);
    expect(c.recipes.map((r) => r.id), ['f1', 'f2']);

    final first = c.recipes.first;
    expect(FavoritesService().isFavorite('f1'), isTrue);
    expect(await c.remove(first), isTrue);
    expect(c.recipes.map((r) => r.id), ['f2']);
    expect(FavoritesService().isFavorite('f1'), isFalse);

    expect(await c.restore(first), isTrue);
    expect(c.recipes.map((r) => r.id), ['f1', 'f2']);
    expect(FavoritesService().isFavorite('f1'), isTrue);
    expect(api.calls, ['favorites', 'unfav f1', 'fav f1']);

    await c.restore(first); // double annulation : sans effet
    expect(c.recipes, hasLength(2));
    expect(api.calls, hasLength(3));
  });

  test('favoris : la liste suit un favori retiré ou ajouté ailleurs', () async {
    final api = _FakeApi();
    final c = FolderController(folderId: favoritesFolderId, api: api);
    await c.load();
    final ids = c.recipes.map((r) => r.id).toList();
    expect(ids, hasLength(2));

    // Retiré depuis une fiche : disparaît de la liste sans rechargement.
    await FavoritesService().setFavorite(c.recipes.first.id, false, api);
    expect(c.recipes.map((r) => r.id), [ids[1]]);
    c.dispose();
  });

  test('dossier numérique : recettes du dossier et retrait du dossier',
      () async {
    final api = _FakeApi();
    final c = FolderController(folderId: '7', api: api);
    await c.load();
    final recipe = c.recipes.single;
    await c.remove(recipe);
    await c.restore(recipe);

    expect(api.calls, ['folder 7', 'unfile 7 d1', 'file 7 d1']);
    expect(c.recipes.single.id, 'd1');
  });

  test('retrait refusé par le serveur : la recette revient à sa place',
      () async {
    for (final id in [favoritesFolderId, '7']) {
      final api = _FakeApi()..saves = false;
      final c = FolderController(folderId: id, api: api);
      await c.load();
      final before = c.recipes.map((r) => r.id).toList();

      expect(await c.remove(c.recipes.first), isFalse, reason: id);
      expect(c.recipes.map((r) => r.id), before, reason: id);
      c.dispose();
    }
  });

  test('annulation refusée par le serveur : la recette reste retirée',
      () async {
    final api = _FakeApi();
    final c = FolderController(folderId: '7', api: api);
    await c.load();
    final recipe = c.recipes.single;
    await c.remove(recipe);

    api.saves = false;
    expect(await c.restore(recipe), isFalse);
    expect(c.recipes, isEmpty);
  });

  test('identifiant absent ou invalide : vide, sans appel', () async {
    for (final id in [null, 'abc']) {
      final api = _FakeApi();
      final c = FolderController(folderId: id, api: api);
      await c.load();
      expect(c.isLoading, isFalse);
      expect(c.recipes, isEmpty);
      expect(api.calls, isEmpty);
    }
  });

  test('un échec de chargement termine le chargement', () async {
    final c = FolderController(
        folderId: favoritesFolderId, api: _FakeApi(failLoad: true));
    await c.load();
    expect(c.isLoading, isFalse);
    expect(c.recipes, isEmpty);
  });

  group('FolderPage', () {
    Future<_FakeApi> pump(WidgetTester tester, Size size,
        {String id = favoritesFolderId, bool back = true}) async {
      setScreenSize(tester, size);
      final api = _FakeApi();
      await tester.pumpWidget(MaterialApp(
        home: FolderPage(
          label: 'Favoris',
          showBackButton: back,
          controller: FolderController(folderId: id, api: api),
        ),
      ));
      await tester.pumpAndSettle();
      return api;
    }

    testWidgets('desktop : grille et retrait par le bouton', (tester) async {
      final api = await pump(tester, const Size(1400, 900));

      expect(find.text('2 recettes'), findsOneWidget);
      expect(find.text('Recette f1'), findsOneWidget);

      await tester.tap(find.byTooltip('Retirer de la liste').first);
      await tester.pumpAndSettle();

      expect(find.text('Recette f1'), findsNothing);
      expect(find.text('1 recette'), findsOneWidget);
      expect(api.calls.last, 'unfav f1');
    });

    testWidgets('mobile : balayage, puis annulation', (tester) async {
      final api = await pump(tester, const Size(400, 860), back: false);
      expect(find.text('2 recettes'), findsOneWidget);

      await tester.drag(find.text('Recette f1'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('1 recette'), findsOneWidget);
      expect(find.textContaining('retiré'), findsOneWidget);

      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(find.text('2 recettes'), findsOneWidget);
      expect(api.calls, ['favorites', 'unfav f1', 'fav f1']);
    });

    testWidgets('mobile : deux balayages, « Annuler » remet le dernier',
        (tester) async {
      final api = await pump(tester, const Size(400, 860), back: false);
      for (final title in ['Recette f1', 'Recette f2']) {
        await tester.drag(find.text(title), const Offset(-500, 0));
        await tester.pumpAndSettle();
      }
      expect(find.text('Aucune recette'), findsOneWidget);

      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(find.text('Recette f2'), findsOneWidget);
      expect(find.text('Recette f1'), findsNothing);
      expect(api.calls.last, 'fav f2');
    });

    testWidgets('mobile : deux balayages refusés, le refus reste affiché',
        (tester) async {
      final api = await pump(tester, const Size(400, 860), back: false);
      api.saves = false;
      for (final title in ['Recette f1', 'Recette f2']) {
        await tester.drag(find.text(title), const Offset(-500, 0));
        await tester.pumpAndSettle();
      }
      expect(find.text('2 recettes'), findsOneWidget);
      expect(find.text(notSavedMessage), findsOneWidget);
      expect(find.textContaining('retiré'), findsNothing);
    });

    testWidgets('dossier vide : message dédié', (tester) async {
      await pump(tester, const Size(400, 860), id: 'abc');
      expect(find.text('Dossier vide'), findsOneWidget);
      expect(find.text('Aucune recette'), findsOneWidget);
    });

    testWidgets('retour : seulement dans un dossier, pas sur l onglet Favoris',
        (tester) async {
      await pump(tester, const Size(400, 860), id: '7');
      expect(find.byTooltip('Retour'), findsOneWidget);
      await pump(tester, const Size(1400, 900), id: '7');
      expect(find.text('Retour'), findsOneWidget);
    });

    testWidgets('onglet Favoris : pas de retour', (tester) async {
      await pump(tester, const Size(400, 860), back: false);
      expect(find.byTooltip('Retour'), findsNothing);
    });

    testWidgets('pendant le chargement : pas encore de nombre de recettes',
        (tester) async {
      setScreenSize(tester, const Size(400, 860));
      await tester.pumpWidget(MaterialApp(
        home: FolderPage(
          label: 'Favoris',
          controller:
              FolderController(folderId: favoritesFolderId, api: _FakeApi()),
        ),
      ));
      expect(find.text('Favoris'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.textContaining('recette'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('2 recettes'), findsOneWidget);
    });

    for (final (device, size) in [
      ('téléphone', const Size(400, 860)),
      ('ordinateur', const Size(1400, 900)),
    ]) {
      testWidgets('retrait refusé, $device : la recette revient, on le dit',
          (tester) async {
        final api = await pump(tester, size);
        api.saves = false;
        if (size.width < 768) {
          await tester.drag(find.text('Recette f1'), const Offset(-500, 0));
        } else {
          await tester.tap(find.byTooltip('Retirer de la liste').first);
        }
        await tester.pumpAndSettle();
        expect(find.text('Recette f1'), findsOneWidget);
        expect(find.text('2 recettes'), findsOneWidget);
        expect(find.text(notSavedMessage), findsOneWidget);
        expect(find.textContaining('retiré'), findsNothing);
      });
    }

    testWidgets('carte : annoncée avec sa durée et son type', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, const Size(400, 860));
      expect(find.text('1h 30min · Dessert'), findsOneWidget);
      expect(find.bySemanticsLabel('Recette : Recette f2, 1h 30min · Dessert'),
          findsOneWidget);
      handle.dispose();
    });

    for (final (device, size) in [
      ('petit téléphone', const Size(320, 640)),
      ('tablette', const Size(768, 1024)),
    ]) {
      testWidgets('noms longs et texte doublé, $device : rien ne déborde',
          (tester) async {
        setScreenSize(tester, size);
        await tester.pumpWidget(MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: FolderPage(
            label: 'Les recettes préférées de toute la famille en hiver',
            controller: FolderController(
                folderId: '7', api: _FakeApi(longTitles: true)),
          ),
        ));
        await tester.pumpAndSettle();
        expect(find.textContaining('interminable'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
