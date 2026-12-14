import 'dart:async';

import 'package:eco_diet_v0/models/public_profile.dart';
import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/pages/user_profile/user_profile_controller.dart';
import 'package:eco_diet_v0/pages/user_profile/user_profile_page.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/social_service.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_account.dart';

// État et actions du profil d'un membre. `user_profile_page_test.dart` couvre
// la page entière.

RecipePreview _r(String id) => RecipePreview(
    recipeId: id,
    title: 'Recette $id',
    photo: '',
    durationMinutes: 20,
    dishTypeLabel: 'dessert');

PublicProfile _p(String id, {int followers = 0}) =>
    PublicProfile(userId: id, pseudo: id, followerCount: followers);

/// Fausse API : seules les méthodes utilisées par la page sont simulées.
class _FakeApi implements EcoDietApi {
  _FakeApi() {
    service = _FakeSocial(calls);
  }

  final List<String> calls = [];
  late final _FakeSocial service;

  /// Faux sans compte : pas d'accès aux profils.
  bool hasSocial = true;

  @override
  String? supabaseUserId = 'moi';

  List<RecipePreview> recipes = [];

  /// Lancée à la lecture des recettes, si elle est donnée.
  Object? failure;

  @override
  SocialService? get social => hasSocial ? service : null;

  @override
  Future<List<RecipePreview>> getRecipesByAuthor(String userId) async {
    calls.add('recipes $userId');
    final (answer, refusal) = (recipes, failure);
    if (refusal != null) throw refusal;
    return answer;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Comme le vrai service : un abonnement accepté prévient
/// [SocialService.changes], un refus ne prévient personne.
class _FakeSocial implements SocialService {
  _FakeSocial(this.calls);

  final List<String> calls;

  PublicProfile? profile = _p('lea');
  bool follows = false;

  /// Lancées à la lecture du profil, de l'abonnement, ou à l'envoi.
  Object? profileFailure;
  Object? followingFailure;
  Object? sendFailure;

  /// Retient la prochaine lecture du profil, ou l'envoi.
  Completer<void>? hold;
  Completer<void>? sendHold;

  @override
  Future<PublicProfile?> profileById(String id) async {
    calls.add('profile $id');
    // Réponse et refus connus au moment de la demande.
    final (answer, refusal) = (profile, profileFailure);
    await hold?.future;
    if (refusal != null) throw refusal;
    return answer;
  }

  @override
  Future<bool> isFollowing(String otherId) async {
    calls.add('following? $otherId');
    final (answer, refusal) = (follows, followingFailure);
    if (refusal != null) throw refusal;
    return answer;
  }

  @override
  Future<void> follow(String otherId) => _send('follow $otherId', true);

  @override
  Future<void> unfollow(String otherId) => _send('unfollow $otherId', false);

  Future<void> _send(String call, bool value) async {
    calls.add(call);
    await sendHold?.future;
    if (sendFailure case final refusal?) throw refusal;
    follows = value;
    SocialService.changes.value++;
  }

  @override
  Future<List<PublicProfile>> followers(String id) async {
    calls.add('followers $id');
    return [_p('tom')];
  }

  @override
  Future<List<PublicProfile>> following(String id) async {
    calls.add('following $id');
    return [_p('zoe')];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// Compte connecté qui compte les lectures des abonnements.
class _CountingAccount extends FakeAccount {
  int reads = 0;

  @override
  bool get followsReadable {
    reads++;
    return super.followsReadable;
  }
}

const _refused = SocialException('Refusé par le service.');
const _offline = 'Profil indisponible : vérifie ta connexion.';
const _noProfile = "Ce membre n'a pas encore de profil public.";

/// Lectures d'un chargement complet du profil de Léa.
const _allReads = ['profile lea', 'recipes lea', 'following? lea'];

Future<bool> _accept(String pseudo) async => true;
Future<bool> _cancel(String pseudo) async => false;
Future<bool> _neverAsked(String pseudo) => fail('pseudo demandé à tort');

List<String> _ids(UserProfileController c) => [for (final r in c.recipes) r.id];

void main() {
  late _FakeApi api;

  setUp(() => api = _FakeApi());

  UserProfileController controller({String? userId = 'lea'}) {
    final c = UserProfileController(userId: userId, api: api);
    addTearDown(c.dispose);
    return c;
  }

  /// Contrôleur dont le profil est déjà lu, sans trace des lectures.
  Future<UserProfileController> loaded({String? userId = 'lea'}) async {
    final c = controller(userId: userId);
    await c.load();
    api.calls.clear();
    return c;
  }

  group('chargement', () {
    test('attente, puis profil, recettes et abonnement', () async {
      api.recipes = [_r('a'), _r('b')];
      api.service.follows = true;
      final c = controller();
      expect(c.isLoading, isTrue);
      expect(c.profile, isNull);
      expect(c.isFollowing, isFalse);
      expect(c.isBusy, isFalse);

      await c.load();
      expect(c.isLoading, isFalse);
      expect(c.profile?.pseudo, 'lea');
      expect(_ids(c), ['a', 'b']);
      expect(c.isFollowing, isTrue);
      expect(c.isMe, isFalse);
      expect(c.error, isNull);
      expect(api.calls, _allReads);
    });

    test('prévient la page une seule fois, à la fin', () async {
      final c = controller();
      final states = <bool>[];
      c.addListener(() => states.add(c.isLoading));
      await c.load();
      expect(states, [false]);
    });

    test('son propre profil : l abonnement n est jamais vérifié', () async {
      api.supabaseUserId = 'lea';
      api.service.follows = true;
      final c = controller();
      await c.load();
      expect(c.isMe, isTrue);
      expect(c.isFollowing, isFalse);
      expect(c.profile?.pseudo, 'lea');
      expect(c.error, isNull);
      expect(api.calls, ['profile lea', 'recipes lea']);
    });

    test('membre sans profil public : le dit', () async {
      api.service.profile = null;
      final c = controller();
      await c.load();
      expect(c.profile, isNull);
      expect(c.isLoading, isFalse);
      expect(c.error, _noProfile);
    });
  });

  group('rien à demander', () {
    for (final (name, userId, hasSocial, message) in [
      ('sans compte', 'lea', false, 'Connecte-toi pour voir les profils.'),
      ('sans identifiant', null, true, 'Profil introuvable.'),
      (
        'ni compte ni identifiant',
        null,
        false,
        'Connecte-toi pour voir les profils.'
      ),
    ]) {
      test('$name : « $message », sans rien lire', () async {
        api
          ..hasSocial = hasSocial
          ..supabaseUserId = hasSocial ? 'moi' : null;
        final c = controller(userId: userId);
        var notified = 0;
        c.addListener(() => notified++);
        await c.load();
        expect(c.error, message);
        expect(c.isLoading, isFalse);
        expect(c.isMe, isFalse);
        expect(notified, 1);
        expect(api.calls, isEmpty);
      });
    }

    test('« mon profil » et l accès sont relus à chaque fois', () async {
      final c = controller();
      expect(c.isMe, isFalse);
      api.supabaseUserId = 'lea';
      expect(c.isMe, isTrue);
      api.supabaseUserId = null;
      expect(c.isMe, isFalse);

      api.hasSocial = false;
      await c.load();
      expect(api.calls, isEmpty);
      api.hasSocial = true;
      await c.load();
      expect(api.calls, _allReads);
      expect(c.error, isNull);
    });

    test('session perdue : le profil déjà lu reste', () async {
      api.recipes = [_r('a')];
      api.service.follows = true;
      final c = await loaded();
      api.hasSocial = false;
      await c.load();
      expect(c.profile?.pseudo, 'lea');
      expect(_ids(c), ['a']);
      expect(c.isFollowing, isTrue);
      expect(c.error, 'Connecte-toi pour voir les profils.');
      expect(api.calls, isEmpty);
    });
  });

  group('erreur', () {
    for (final (name, fail, message) in [
      (
        'profil refusé par le service : son message',
        (_FakeApi api) => api.service.profileFailure = _refused,
        _refused.message,
      ),
      (
        'profil, erreur imprévue',
        (_FakeApi api) => api.service.profileFailure = StateError('imprévu'),
        _offline,
      ),
      (
        'recettes illisibles',
        (_FakeApi api) => api.failure = Exception('panne'),
        _offline,
      ),
      (
        'abonnement illisible',
        (_FakeApi api) => api.service.followingFailure = Exception('panne'),
        _offline,
      ),
    ]) {
      test('$name ; puis un nouvel essai réussi', () async {
        fail(api);
        final c = controller();
        var notified = 0;
        c.addListener(() => notified++);
        await c.load();
        expect(c.error, message);
        expect(c.isLoading, isFalse);
        expect(c.profile, isNull);
        expect(notified, 1);

        api.failure = null;
        api.service
          ..profileFailure = null
          ..followingFailure = null;
        await c.load();
        expect(c.error, isNull);
        expect(c.profile?.pseudo, 'lea');
      });

      test('$name, au rechargement : ce qui est affiché reste', () async {
        api.recipes = [_r('a')];
        api.service.follows = true;
        final c = await loaded();
        fail(api);
        api.recipes = [_r('b')];
        await c.load();
        expect(c.profile?.pseudo, 'lea');
        expect(_ids(c), ['a']);
        expect(c.isFollowing, isTrue);
        expect(c.isLoading, isFalse);
        expect(c.error, message);
      });
    }
  });

  group('rechargement', () {
    test('après un changement de profil ou d abonnement, sans attente',
        () async {
      final c = await loaded();
      final loading = <bool>[];
      c.addListener(() => loading.add(c.isLoading));

      api.recipes = [_r('a')];
      api.service
        ..profile = _p('lea', followers: 3)
        ..follows = true;
      SocialService.changes.value++;
      expect(c.isLoading, isFalse);
      await pumpEventQueue();
      expect(c.profile?.followerCount, 3);
      expect(c.isFollowing, isTrue);
      expect(_ids(c), ['a']);
      expect(loading, [false]);
      expect(api.calls, _allReads);
    });

    test('l ancien message reste pendant la lecture', () async {
      api.service.profileFailure = _refused;
      final c = await loaded();
      api.service.profileFailure = null;
      final retry = c.load();
      expect(c.error, _refused.message);
      expect(c.isLoading, isFalse);
      await retry;
      expect(c.error, isNull);
    });

    test('profil supprimé entre-temps : le dit', () async {
      final c = await loaded();
      api.service.profile = null;
      await c.load();
      expect(c.profile, isNull);
      expect(c.error, _noProfile);
    });
  });

  // Comportement d'origine, gardé tel quel : défauts notés dans
  // docs/ROADMAP.md (« Défauts connus »).
  group('deux choses en même temps', () {
    /// Lance une lecture ; terminer le résultat y répond.
    Completer<void> startLoad(UserProfileController c,
        {PublicProfile? profile, Object? failure}) {
      final hold = Completer<void>();
      api.service
        ..profile = profile
        ..profileFailure = failure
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
      final first = startLoad(c, profile: _p('lea', followers: 1));
      final second = startLoad(c, profile: _p('lea', followers: 2));
      await answer(second);
      expect(c.profile?.followerCount, 2);
      await answer(first);
      expect(c.profile?.followerCount, 1);
    });

    test('une réussite efface le refus arrivé avant elle', () async {
      final c = controller();
      final refused = startLoad(c, failure: _refused);
      final accepted = startLoad(c, profile: _p('lea'));
      await answer(refused);
      expect(c.error, _refused.message);
      await answer(accepted);
      expect(c.error, isNull);
      expect(c.profile, isNotNull);
    });

    test('connexion à ce compte pendant la lecture : aucun abonnement',
        () async {
      api.service.follows = true;
      final c = controller();
      final hold = startLoad(c, profile: _p('lea'));
      api.supabaseUserId = 'lea';
      await answer(hold);
      expect(c.isMe, isTrue);
      expect(c.isFollowing, isFalse);
      expect(c.error, isNull);
    });

    test('autre compte pendant la lecture de son propre profil : message',
        () async {
      api.supabaseUserId = 'lea';
      final c = controller();
      final hold = startLoad(c, profile: _p('lea'));
      api.supabaseUserId = 'moi';
      await answer(hold);
      expect(c.profile?.pseudo, 'lea');
      expect(c.isFollowing, isFalse);
      expect(c.error, _offline);
    });
  });

  group('abonnement', () {
    test('s abonner : le pseudo d abord, puis l envoi, puis la relecture',
        () async {
      final c = await loaded();
      final answer = Completer<bool>();
      final asked = <String>[];
      final sendHold = api.service.sendHold = Completer<void>();
      final sending = c.toggleFollow(ensureProfile: (pseudo) {
        asked.add(pseudo);
        return answer.future;
      });
      expect(asked, ['lea']);
      await pumpEventQueue();
      expect(c.isBusy, isFalse, reason: 'le pseudo n est pas encore choisi');
      expect(api.calls, isEmpty);

      answer.complete(true);
      await pumpEventQueue();
      expect(c.isBusy, isTrue);
      expect(api.calls, ['follow lea']);
      expect(c.isFollowing, isFalse, reason: 'rien ne change avant la réponse');

      api.service.profile = _p('lea', followers: 1);
      final hold = api.service.hold = Completer<void>();
      sendHold.complete();
      expect(await sending, isNull);
      expect(c.isBusy, isFalse);
      expect(c.isFollowing, isFalse, reason: 'le bouton attend la relecture');
      expect(c.profile?.followerCount, 0);

      hold.complete();
      await pumpEventQueue();
      expect(c.isFollowing, isTrue);
      expect(c.profile?.followerCount, 1);
      expect(api.calls, ['follow lea', ..._allReads]);
    });

    test('se désabonner : le pseudo n est pas demandé', () async {
      api.service.follows = true;
      final c = await loaded();
      final sendHold = api.service.sendHold = Completer<void>();
      final sending = c.toggleFollow(ensureProfile: _neverAsked);
      expect(c.isBusy, isTrue);
      expect(c.isFollowing, isTrue);
      sendHold.complete();
      expect(await sending, isNull);
      await pumpEventQueue();
      expect(c.isBusy, isFalse);
      expect(c.isFollowing, isFalse);
      expect(api.calls, ['unfollow lea', ..._allReads]);
    });

    test('pseudo annulé : rien n est envoyé, la page n est pas prévenue',
        () async {
      final c = await loaded();
      var notified = 0;
      c.addListener(() => notified++);
      expect(await c.toggleFollow(ensureProfile: _cancel), isNull);
      expect(api.calls, isEmpty);
      expect(c.isBusy, isFalse);
      expect(notified, 0);
    });

    for (final (name, follows) in [
      ('abonnement', false),
      ('désabonnement', true)
    ]) {
      test('$name refusé : le message, rien ne change, on peut réessayer',
          () async {
        api.service
          ..follows = follows
          ..sendFailure = _refused;
        final c = await loaded();
        final busy = <bool>[];
        c.addListener(() => busy.add(c.isBusy));
        expect(await c.toggleFollow(ensureProfile: _accept), _refused.message);
        await pumpEventQueue();
        expect(busy, [true, false]);
        expect(c.isFollowing, follows);
        expect(c.error, isNull, reason: 'le profil reste affiché');
        expect(api.calls, [if (follows) 'unfollow lea' else 'follow lea']);

        api.service.sendFailure = null;
        expect(await c.toggleFollow(ensureProfile: _accept), isNull);
        await pumpEventQueue();
        expect(c.isFollowing, !follows);
      });
    }

    test('erreur imprévue : pas attrapée, mais le bouton redevient actif',
        () async {
      api.service.sendFailure = StateError('imprévu');
      final c = await loaded();
      await expectLater(
          c.toggleFollow(ensureProfile: _accept), throwsStateError);
      expect(c.isBusy, isFalse);
    });

    test('sans profil affiché, ou sans compte : rien', () async {
      final c = controller();
      expect(await c.toggleFollow(ensureProfile: _neverAsked), isNull);

      await c.load();
      api.calls.clear();
      api.hasSocial = false;
      expect(await c.toggleFollow(ensureProfile: _neverAsked), isNull);
      expect(api.calls, isEmpty);
      expect(c.isBusy, isFalse);
    });

    test('abonné pendant la saisie du pseudo : le choix est relu après',
        () async {
      final c = await loaded();
      expect(
          await c.toggleFollow(ensureProfile: (_) async {
            api.service.follows = true;
            await c.load();
            api.calls.clear();
            return true;
          }),
          isNull);
      expect(api.calls.first, 'unfollow lea');
    });

    test('session perdue pendant la saisie : l envoi part, le refus est dit',
        () async {
      api.service.sendFailure = _refused;
      final c = await loaded();
      expect(
          await c.toggleFollow(ensureProfile: (_) async {
            api.hasSocial = false;
            return true;
          }),
          _refused.message);
      expect(api.calls, ['follow lea']);
    });
  });

  group('listes', () {
    test('abonnés et abonnements : lus à chaque appel du lecteur', () async {
      final c = await loaded();
      final followers = c.listReader(followers: true)!;
      final following = c.listReader(followers: false)!;
      expect(api.calls, isEmpty);

      expect((await followers()).single.userId, 'tom');
      expect((await following()).single.userId, 'zoe');
      await followers();
      expect(api.calls, ['followers lea', 'following lea', 'followers lea']);
    });

    test('session perdue, liste ouverte : elle reste lisible', () async {
      final c = await loaded();
      final followers = c.listReader(followers: true)!;
      api.hasSocial = false;
      expect((await followers()).single.userId, 'tom');
    });

    test('sans profil affiché, ou sans compte : pas de liste', () async {
      final c = controller();
      expect(c.listReader(followers: true), isNull);
      await c.load();
      api.hasSocial = false;
      expect(c.listReader(followers: false), isNull);
    });
  });

  group('après la fermeture', () {
    for (final (name, failure) in [
      ('réussi', null),
      ('refusé', _refused),
      ('interrompu par une panne', Exception('panne')),
    ]) {
      test('un chargement $name se termine sans prévenir personne', () async {
        final hold = api.service.hold = Completer<void>();
        api.service.profileFailure = failure;
        final c = UserProfileController(userId: 'lea', api: api);
        var notified = 0;
        c.addListener(() => notified++);
        final load = c.load();
        c.dispose();
        hold.complete();
        await load; // prévenir après `dispose` lancerait une erreur
        expect(notified, 0);
        expect(c.profile, isNull);
        expect(c.error, isNull);
      });
    }

    test('un changement de profil ou d abonnement ne recharge plus', () async {
      final c = UserProfileController(userId: 'lea', api: api);
      await c.load();
      api.calls.clear();
      c.dispose();
      SocialService.changes.value++;
      await pumpEventQueue();
      expect(api.calls, isEmpty);
    });

    test('fermée pendant la saisie du pseudo : rien n est envoyé', () async {
      // Comportement d'origine, noté dans docs/ROADMAP.md.
      final c = UserProfileController(userId: 'lea', api: api);
      await c.load();
      api.calls.clear();
      expect(
          await c.toggleFollow(ensureProfile: (_) async {
            c.dispose();
            return true;
          }),
          isNull);
      expect(api.calls, isEmpty);
    });

    test('fermée pendant l envoi : il se termine sans prévenir personne',
        () async {
      final c = UserProfileController(userId: 'lea', api: api);
      await c.load();
      api.calls.clear();
      final sendHold = api.service.sendHold = Completer<void>();
      final sending = c.toggleFollow(ensureProfile: _accept);
      await pumpEventQueue();
      c.dispose();
      sendHold.complete();
      expect(await sending, isNull);
      await pumpEventQueue();
      expect(api.calls, ['follow lea']);
    });

    test('recharger sans compte ne lance pas d erreur', () async {
      final c = UserProfileController(userId: 'lea', api: api)..dispose();
      api.hasSocial = false;
      await c.load();
    });
  });

  group('UserProfilePage', () {
    Future<void> pump(WidgetTester tester, UserProfileController c) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
          MaterialApp(home: UserProfilePage(userId: 'lea', controller: c)));
    }

    testWidgets('ouverture : une lecture ; tirer vers le bas : une autre',
        (tester) async {
      await pump(tester, controller());
      await tester.pumpAndSettle();
      expect(api.calls, _allReads);
      await tester.fling(find.text('@lea'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(api.calls, [..._allReads, ..._allReads]);
    });

    for (final (label, follows) in [("S'abonner", false), ('Abonné', true)]) {
      testWidgets('« $label » : inactif pendant l envoi, puis le refus est dit',
          (tester) async {
        // Le pseudo public est lu par `ensurePublicProfile`, hors contrôleur.
        final account = FakeAccount()
          ..publicProfile = {'user_id': fakeAccountId, 'pseudo': 'camille'};
        await account.signIn(tester);
        api.service.follows = follows;
        await pump(tester, controller());
        await tester.pumpAndSettle();
        ButtonStyleButton button() => tester.widget(find.ancestor(
            of: find.text(label),
            matching: find.bySubtype<ButtonStyleButton>()));
        expect(button().enabled, isTrue);

        final sendHold = api.service.sendHold = Completer<void>();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(button().enabled, isFalse);

        api.service.sendFailure = _refused;
        sendHold.complete();
        await tester.pumpAndSettle();
        expect(button().enabled, isTrue);
        expect(find.text(_refused.message), findsOneWidget);
        expect(account.writes, isEmpty);
      });
    }

    testWidgets('page fermée pendant un envoi refusé : aucun message',
        (tester) async {
      api.service
        ..follows = true
        ..sendFailure = _refused;
      final sendHold = api.service.sendHold = Completer<void>();
      await pump(tester, controller());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abonné'));
      await tester.pump();
      unawaited(tester
          .state<NavigatorState>(find.byType(Navigator))
          .pushReplacement(MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('autre page')))));
      await tester.pumpAndSettle();
      expect(find.byType(UserProfilePage), findsNothing);

      sendHold.complete();
      await tester.pumpAndSettle();
      expect(find.text('autre page'), findsOneWidget);
      expect(find.text(_refused.message), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('liste ouverte : relue à chaque fois que le panneau change',
        (tester) async {
      // Comportement d'origine, noté dans docs/ROADMAP.md.
      await pump(tester, controller());
      await tester.pumpAndSettle();
      api.calls.clear();
      await tester.tap(find.text('0 abonné', findRichText: true));
      await tester.pumpAndSettle();
      expect(api.calls, ['followers lea']);

      // La souris passe sur la poignée, en haut du panneau.
      final sheet = tester.getRect(find.byType(BottomSheet));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(Offset(sheet.center.dx, sheet.top + 20));
      await tester.pumpAndSettle();
      expect(api.calls, ['followers lea', 'followers lea']);
    });

    testWidgets('page fermée : le contrôleur reçu n est pas fermé',
        (tester) async {
      final hold = api.service.hold = Completer<void>();
      final c = controller();
      await pump(tester, c);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      hold.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(c.profile?.pseudo, 'lea');
    });

    testWidgets('page fermée : son propre contrôleur ne relit plus rien',
        (tester) async {
      final account = _CountingAccount()
        ..members = {
          'lea': {'user_id': 'lea', 'pseudo': 'lea'},
        };
      await account.signIn(tester);
      account.reads = 0;
      await tester
          .pumpWidget(const MaterialApp(home: UserProfilePage(userId: 'lea')));
      await tester.pumpAndSettle();
      expect(account.reads, 1);

      await tester.pumpWidget(const SizedBox());
      SocialService.changes.value++;
      await tester.pumpAndSettle();
      expect(account.reads, 1);
    });
  });
}
