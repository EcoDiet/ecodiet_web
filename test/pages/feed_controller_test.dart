import 'dart:async';

import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/models/recipe_display.dart';
import 'package:eco_diet_v0/pages/feed/feed_controller.dart';
import 'package:eco_diet_v0/pages/feed/feed_page.dart';
import 'package:eco_diet_v0/rules/goal_fit.dart' show UserGoal;
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/favorites_service.dart';
import 'package:eco_diet_v0/services/review_service.dart';
import 'package:eco_diet_v0/services/social_service.dart';
import 'package:eco_diet_v0/utils/text_labels.dart' show notSavedMessage;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_account.dart';

// État et actions du fil. `feed_page_test.dart` couvre la page entière.

RecipePreview _r(String id) => RecipePreview(
    recipeId: id,
    title: 'Recette $id',
    photo: '',
    durationMinutes: 20,
    timeBinId: 0,
    dishTypeLabel: 'dessert');

/// Fausse API : seules les méthodes utilisées par le fil sont simulées.
class _FakeApi implements EcoDietApi {
  final List<String> calls = [];

  /// Faux sans compte : pas d'accès au fil.
  bool hasSocial = true;

  @override
  bool isLoggedIn = true;

  List<RecipePreview> feed = [];
  List<RecipePreview> members = [];

  /// Lancée à la lecture du fil, si elle est donnée.
  Object? failure;

  /// Retient la prochaine lecture du fil tant qu'il n'est pas terminé.
  Completer<void>? hold;

  /// Faux si le serveur refuse les favoris.
  bool saves = true;

  /// Retient l'enregistrement d'un favori tant qu'il n'est pas terminé.
  Completer<void>? saveHold;

  @override
  SocialService? get social => hasSocial ? _FakeSocial() : null;

  @override
  Future<UserGoal?> loadGoal({bool force = false}) async {
    calls.add('goal');
    return null;
  }

  @override
  Future<List<RecipePreview>> getFollowingFeed() async {
    calls.add('feed');
    // Réponse et refus connus au moment de la demande.
    final (answer, refusal) = (feed, failure);
    await hold?.future;
    if (refusal != null) throw refusal;
    return answer;
  }

  @override
  Future<List<RecipePreview>> getRecentMemberRecipes({int limit = 12}) async {
    calls.add('members');
    return members;
  }

  @override
  Future<bool> toggleFavorite(String recipeId, {bool? favorite}) async {
    calls.add('${favorite == true ? 'fav' : 'unfav'} $recipeId');
    await saveHold?.future;
    return saves;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class _FakeSocial implements SocialService {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Compte connecté qui compte les lectures de ses abonnements.
class _CountingAccount extends FakeAccount {
  int reads = 0;

  @override
  bool get followsReadable {
    reads++;
    return super.followsReadable;
  }
}

const _offline = SocialException('Fil indisponible : vérifie ta connexion.');

List<String> _ids(List<RecipeDisplayModel> recipes) =>
    [for (final recipe in recipes) recipe.id];

void main() {
  late _FakeApi api;

  setUp(() {
    api = _FakeApi();
    FavoritesService().clear();
  });

  FeedController controller() {
    final c = FeedController(api: api);
    addTearDown(c.dispose);
    return c;
  }

  group('chargement', () {
    test('attente, puis les recettes suivies, sans demander de suggestions',
        () async {
      api.feed = [_r('a'), _r('b')];
      final c = controller();
      expect(c.isLoading, isTrue);

      await c.load();
      expect(c.isLoading, isFalse);
      expect(_ids(c.feed), ['a', 'b']);
      expect(c.suggestions, isEmpty);
      expect(c.error, isNull);
      expect(api.calls, ['feed']);
    });

    test('fil vide : les suggestions sont demandées', () async {
      api.members = [_r('m1'), _r('m2')];
      final c = controller();
      await c.load();
      expect(c.isLoading, isFalse);
      expect(c.feed, isEmpty);
      expect(_ids(c.suggestions), ['m1', 'm2']);
      expect(api.calls, ['feed', 'members']);
    });

    test('premier affichage : l objectif est lu une seule fois', () async {
      api.feed = [_r('a')];
      final c = controller();
      await c.start();
      await c.load();
      expect(api.calls, ['goal', 'feed', 'feed']);
    });

    test('prévient la page au début et à la fin', () async {
      final c = controller();
      final states = <bool>[];
      c.addListener(() => states.add(c.isLoading));
      await c.load();
      expect(states, [true, false]);
    });
  });

  group('sans compte', () {
    test('rien n est demandé, sauf l objectif (remis à zéro par l API)',
        () async {
      api.hasSocial = false;
      final c = controller();
      var notified = 0;
      c.addListener(() => notified++);
      await c.start();
      expect(c.hasAccess, isFalse);
      expect(c.isLoading, isFalse);
      expect(c.error, isNull);
      expect(notified, 1);
      expect(api.calls, ['goal']);
    });

    test('l accès est relu à chaque fois, sans recharger', () async {
      api.hasSocial = false;
      final c = controller();
      await c.load();
      expect(c.hasAccess, isFalse);

      api.hasSocial = true;
      expect(c.hasAccess, isTrue);
      api.hasSocial = false;
      expect(c.hasAccess, isFalse);
      expect(api.calls, isEmpty);
    });

    test('session perdue : les recettes déjà lues restent en mémoire',
        () async {
      api.feed = [_r('a')];
      final c = controller();
      await c.load();
      api.hasSocial = false;
      await c.load();
      expect(c.hasAccess, isFalse);
      expect(c.isLoading, isFalse);
      expect(_ids(c.feed), ['a']);
    });
  });

  group('erreur', () {
    test('le message du service, puis un nouvel essai réussi', () async {
      api.failure = _offline;
      final c = controller();
      await c.load();
      expect(c.error, _offline.message);
      expect(c.isLoading, isFalse);
      expect(api.calls, ['feed']);

      api
        ..failure = null
        ..feed = [_r('a')];
      final retry = c.load();
      expect(c.error, isNull, reason: 'le message part dès le nouvel essai');
      expect(c.isLoading, isTrue);
      await retry;
      expect(c.isLoading, isFalse);
      expect(c.error, isNull);
      expect(_ids(c.feed), ['a']);
    });

    test('au rechargement : le message, et les recettes déjà lues restent',
        () async {
      api.feed = [_r('a')];
      final c = controller();
      await c.load();
      api.failure = _offline;
      await c.load();
      expect(c.error, _offline.message);
      expect(c.isLoading, isFalse);
      expect(_ids(c.feed), ['a']);
    });

    test('toute autre erreur n est pas attrapée : l attente reste affichée',
        () async {
      // Comportement d'origine, noté dans docs/ROADMAP.md (« Défauts connus »).
      api.failure = StateError('imprévu');
      final c = controller();
      await expectLater(c.load(), throwsStateError);
      expect(c.isLoading, isTrue);
      expect(c.error, isNull);
    });
  });

  group('rechargement', () {
    for (final (name, changes) in [
      ('un abonnement', SocialService.changes),
      ('un avis', ReviewService.changes),
    ]) {
      test('après $name : recettes relues, sans réafficher l attente',
          () async {
        api.feed = [_r('a')];
        final c = controller();
        await c.load();
        final loading = <bool>[];
        c.addListener(() => loading.add(c.isLoading));

        api.feed = [_r('b'), _r('a')];
        changes.value++;
        await pumpEventQueue();
        expect(_ids(c.feed), ['b', 'a']);
        expect(loading, [false, false]);
        expect(api.calls, ['feed', 'feed']);
      });
    }

    test('des suggestions affichées suffisent à ne pas montrer l attente',
        () async {
      api.members = [_r('m1')];
      final c = controller();
      await c.load();
      final reload = c.load();
      expect(c.isLoading, isFalse);
      await reload;
    });

    test('rien d affiché : l attente revient', () async {
      final c = controller();
      await c.load();
      final reload = c.load();
      expect(c.isLoading, isTrue);
      await reload;
      expect(c.isLoading, isFalse);
    });

    test('premier abonnement : les suggestions laissent la place au fil',
        () async {
      api.members = [_r('m1')];
      final c = controller();
      await c.load();
      api.feed = [_r('a')];
      await c.load();
      expect(_ids(c.feed), ['a']);
      expect(c.suggestions, isEmpty);
    });

    test('dernier désabonnement : le fil laisse la place aux suggestions',
        () async {
      api.feed = [_r('a')];
      final c = controller();
      await c.load();
      api
        ..feed = []
        ..members = [_r('m1')];
      await c.load();
      expect(c.feed, isEmpty);
      expect(_ids(c.suggestions), ['m1']);
    });
  });

  // Comportement d'origine, gardé tel quel : défauts notés dans
  // docs/ROADMAP.md (« Défauts connus »).
  group('deux chargements en même temps', () {
    /// Lance une lecture du fil ; terminer le résultat y répond.
    Completer<void> startLoad(FeedController c,
        {List<RecipePreview> feed = const [], Object? failure}) {
      final hold = Completer<void>();
      api
        ..feed = feed
        ..failure = failure
        ..hold = hold;
      unawaited(c.load());
      return hold;
    }

    Future<void> answer(Completer<void> hold) {
      hold.complete();
      return pumpEventQueue();
    }

    test('la dernière réponse reçue l emporte, même pour une demande ancienne',
        () async {
      final c = controller();
      final first = startLoad(c, feed: [_r('ancien')]);
      final second = startLoad(c, feed: [_r('nouveau')]);
      await answer(second);
      expect(_ids(c.feed), ['nouveau']);
      await answer(first);
      expect(_ids(c.feed), ['ancien']);
    });

    test('un refus reste affiché malgré la réussite qui suit', () async {
      final c = controller();
      final refused = startLoad(c, failure: _offline);
      final accepted = startLoad(c, feed: [_r('a')]);
      await answer(refused);
      await answer(accepted);
      expect(_ids(c.feed), ['a']);
      expect(c.error, _offline.message);
    });

    test('un refus tardif s affiche par-dessus des recettes à jour', () async {
      final c = controller();
      final refused = startLoad(c, failure: _offline);
      final accepted = startLoad(c, feed: [_r('a')]);
      await answer(accepted);
      expect(c.error, isNull);
      await answer(refused);
      expect(_ids(c.feed), ['a']);
      expect(c.error, _offline.message);
    });
  });

  group('favori', () {
    late FeedController c;
    late RecipeDisplayModel recipe;

    setUp(() async {
      api.feed = [_r('a')];
      c = controller();
      await c.load();
      recipe = c.feed.single;
      api.calls.clear();
    });

    test('ajouté, puis retiré', () async {
      expect(await c.toggleFavorite(recipe), isTrue);
      expect(FavoritesService().isFavorite('a'), isTrue);
      expect(await c.toggleFavorite(recipe), isTrue);
      expect(FavoritesService().isFavorite('a'), isFalse);
      expect(api.calls, ['fav a', 'unfav a']);
    });

    test('refusé : le cœur revient et `false` est renvoyé', () async {
      api.saves = false;
      expect(await c.toggleFavorite(recipe), isFalse);
      expect(FavoritesService().isFavorite('a'), isFalse);
      expect(c.isLoggedIn, isTrue);
    });

    test('session perdue : rien n est envoyé', () async {
      api.isLoggedIn = false;
      expect(await c.toggleFavorite(recipe), isFalse);
      expect(c.isLoggedIn, isFalse);
      expect(api.calls, isEmpty);
    });
  });

  group('après la fermeture', () {
    for (final (name, failure) in [('réussi', null), ('refusé', _offline)]) {
      test('un chargement $name se termine sans prévenir personne', () async {
        final hold = api.hold = Completer<void>();
        api
          ..feed = [_r('a')]
          ..failure = failure;
        final c = FeedController(api: api);
        var notified = 0;
        c.addListener(() => notified++);
        final load = c.load();
        expect(notified, 1);

        c.dispose();
        hold.complete();
        await load; // prévenir après `dispose` lancerait une erreur
        expect(notified, 1);
        expect(c.feed, isEmpty);
        expect(c.error, isNull);
      });
    }

    test('un abonnement ou un avis ne recharge plus rien', () async {
      final c = FeedController(api: api);
      await c.load();
      api.calls.clear();
      c.dispose();
      SocialService.changes.value++;
      ReviewService.changes.value++;
      await pumpEventQueue();
      expect(api.calls, isEmpty);
    });

    test('recharger ne lance pas d erreur', () async {
      final c = FeedController(api: api)..dispose();
      await c.load();
      api.hasSocial = false;
      await c.load();
    });
  });

  group('FeedPage', () {
    Future<void> pump(WidgetTester tester, FeedController c) =>
        tester.pumpWidget(MaterialApp(home: FeedPage(controller: c)));

    /// Touche le cœur de la recette, d'abord amenée à l'écran.
    Future<void> tapHeart(WidgetTester tester) async {
      final heart = find.byTooltip('Ajouter aux favoris');
      await tester.ensureVisible(heart);
      await tester.pumpAndSettle();
      await tester.tap(heart);
      await tester.pumpAndSettle();
    }

    testWidgets('ouverture : objectif, puis recettes', (tester) async {
      api.feed = [_r('a')];
      await pump(tester, controller());
      await tester.pumpAndSettle();
      expect(api.calls, ['goal', 'feed']);
    });

    testWidgets('« Réessayer » et tirer vers le bas : seulement les recettes',
        (tester) async {
      api.failure = _offline;
      await pump(tester, controller());
      await tester.pumpAndSettle();
      api
        ..failure = null
        ..feed = [_r('a')];
      await tester.tap(find.text('Réessayer'));
      await tester.pumpAndSettle();
      expect(api.calls, ['goal', 'feed', 'feed']);

      await tester.fling(find.text('Fil'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(api.calls, ['goal', 'feed', 'feed', 'feed']);
    });

    testWidgets('favori refusé : le message seulement si on est connecté',
        (tester) async {
      api
        ..feed = [_r('a')]
        ..saves = false
        ..isLoggedIn = false;
      await pump(tester, controller());
      await tester.pumpAndSettle();
      await tapHeart(tester);
      expect(find.text(notSavedMessage), findsNothing);

      api.isLoggedIn = true;
      await tapHeart(tester);
      expect(api.calls.last, 'fav a');
      expect(find.text(notSavedMessage), findsOneWidget);
    });

    testWidgets('favori refusé après la fermeture : le message est dit',
        (tester) async {
      final hold = api.saveHold = Completer<void>();
      api
        ..feed = [_r('a')]
        ..saves = false;
      await pump(tester, controller());
      await tester.pumpAndSettle();
      await tapHeart(tester);

      unawaited(tester
          .state<NavigatorState>(find.byType(Navigator))
          .pushReplacement(MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('autre page')))));
      await tester.pumpAndSettle();
      expect(find.byType(FeedPage), findsNothing);

      hold.complete();
      await tester.pumpAndSettle();
      expect(find.text('autre page'), findsOneWidget);
      expect(find.text(notSavedMessage), findsOneWidget);
    });

    testWidgets('session ouverte ou perdue : vue au prochain affichage',
        (tester) async {
      api
        ..feed = [_r('a')]
        ..hasSocial = false;
      final c = controller();
      await pump(tester, c);
      await tester.pumpAndSettle();
      expect(find.text('Se connecter'), findsOneWidget);

      api.hasSocial = true;
      await c.load();
      await tester.pumpAndSettle();
      expect(find.text('Recette a'), findsOneWidget);

      // Même sans nouvelle lecture du fil.
      api.hasSocial = false;
      await pump(tester, c);
      expect(find.text('Se connecter'), findsOneWidget);
      expect(find.text('Recette a'), findsNothing);
    });

    testWidgets('page fermée pendant un chargement : aucune erreur',
        (tester) async {
      final hold = api.hold = Completer<void>();
      api.feed = [_r('a')];
      final c = controller();
      await pump(tester, c);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      hold.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // Donné par le test : la page ne l'a pas fermé.
      expect(_ids(c.feed), ['a']);
    });

    testWidgets('page fermée : son propre contrôleur ne relit plus rien',
        (tester) async {
      final account = _CountingAccount();
      await account.signIn(tester);
      account.reads = 0;
      await tester.pumpWidget(const MaterialApp(home: FeedPage()));
      await tester.pumpAndSettle();
      expect(account.reads, 1);

      await tester.pumpWidget(const SizedBox());
      SocialService.changes.value++;
      await tester.pumpAndSettle();
      expect(account.reads, 1);
    });
  });
}
