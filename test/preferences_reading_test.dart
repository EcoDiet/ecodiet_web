import 'dart:async';
import 'dart:convert';

import 'package:eco_diet_v0/pages/taste_swipe_page.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/goal_fit.dart';
import 'package:eco_diet_v0/services/supabase_account.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, AuthFlowType, SupabaseClient;

// Régime et allergies : une lecture impossible n'est jamais prise pour
// « aucune préférence ». Vraie API, faux serveur à deux comptes.

const _url = 'https://projet.supabase.test';
const _ana = '11111111-2222-3333-4444-555555555555';
const _bob = '99999999-2222-3333-4444-555555555555';
const _profilePath = '/rest/v1/utilisateurs';

Map<String, dynamic> _session(String id) {
  String part(Object v) =>
      base64Url.encode(utf8.encode(jsonEncode(v))).replaceAll('=', '');
  final jwt = '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({
        'sub': id,
        'role': 'authenticated',
        'exp': 4102444800,
      })}.signature';
  return {
    'access_token': jwt,
    'token_type': 'bearer',
    'expires_in': 3600,
    'expires_at': 4102444800,
    'refresh_token': 'renouvellement',
    'user': {
      'id': id,
      'aud': 'authenticated',
      'role': 'authenticated',
      'email': '$id@exemple.fr',
      'app_metadata': <String, Object>{},
      'user_metadata': <String, Object>{},
      'created_at': '2026-12-09T10:00:00Z',
    },
  };
}

http.Response _json(int status, Object body) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  /// Faux stockage de l'appareil. Comme sur le web, une écriture peut
  /// traîner (chiffrement) alors qu'un effacement est immédiat.
  late Map<String, String> disk;
  late Map<String, Completer<void>> heldWrites;

  Future<Object?> serveStorage(MethodCall call) async {
    final arguments = call.arguments as Map;
    final key = arguments['key'] as String?;
    switch (call.method) {
      case 'write':
        await heldWrites[key]?.future;
        disk[key!] = arguments['value'] as String;
      case 'read':
        return disk[key];
      case 'delete':
        disk.remove(key);
      case 'readAll':
        return disk;
    }
    return null;
  }

  const storage = FlutterSecureStorage();
  final api = EcoDietApi();
  late SupabaseClient client;

  /// Lignes `utilisateurs` du faux serveur, par compte.
  late Map<String, Map<String, dynamic>> rows;
  late List<http.Request> requests;
  late bool readsFail;
  late bool writesFail;

  /// Le serveur prend la modification, mais sa réponse n'arrive pas.
  late bool writeAnswersLost;

  /// Document `user_state` du faux serveur.
  late Map<String, dynamic>? state;
  late bool stateFails;

  /// Retient la réponse au prochain envoi du profil.
  Completer<void>? heldWrite;

  /// Retient la prochaine lecture du profil ; la ligne renvoyée est celle du
  /// moment où la demande est partie.
  Completer<void>? heldRead;

  Future<http.Response> profileAnswer(http.Request request) async {
    final id = request.url.queryParameters['user_id']!.substring(3);
    if (request.method == 'PATCH') {
      final held = heldWrite;
      heldWrite = null;
      if (held != null) await held.future;
      if (writesFail) return _json(400, {'message': 'refusé'});
      rows[id]!
          .addAll(Map<String, dynamic>.from(jsonDecode(request.body) as Map));
      return writeAnswersLost
          ? _json(400, {'message': 'réponse perdue'})
          : _json(200, <Object>[]);
    }
    final answer = readsFail
        ? _json(400, {'message': 'panne'})
        : _json(200, [if (rows[id] case final row?) row]);
    final held = heldRead;
    heldRead = null;
    if (held != null) await held.future;
    return answer;
  }

  Future<http.Response> serve(http.Request request) async {
    switch (request.url.path) {
      case '/auth/v1/token':
        final email = (jsonDecode(request.body) as Map)['email'] as String;
        return _json(200, _session(email.startsWith('ana') ? _ana : _bob));
      case '/auth/v1/logout':
        return http.Response('', 204);
      case _profilePath:
        return profileAnswer(request);
      case '/rest/v1/user_state':
        if (stateFails) return _json(400, {'message': 'panne'});
        return request.method == 'GET'
            ? _json(200, [
                if (state != null) {'state': state}
              ])
            : http.Response('', 201);
    }
    return _json(404, {'message': 'inattendu'});
  }

  setUp(() {
    disk = {};
    heldWrites = {};
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
        serveStorage);
    requests = [];
    readsFail = false;
    writesFail = false;
    writeAnswersLost = false;
    state = null;
    heldRead = null;
    heldWrite = null;
    stateFails = false;
    rows = {
      _ana: {
        'nom': 'Durand',
        'prenom': 'Ana',
        'pseudo': 'ana',
        'regime': 'vegetarian',
        'allergies': ['gluten'],
        'objectif': 'gain_muscle',
      },
      _bob: {
        'nom': 'Petit',
        'prenom': 'Bob',
        'pseudo': 'bob',
        'regime': null,
        'allergies': ['nuts'],
        'objectif': null,
      },
    };
    client = SupabaseClient(
      _url,
      'cle-publique',
      httpClient: MockClient((request) async {
        requests.add(request);
        final r = await serve(request);
        return http.Response.bytes(r.bodyBytes, r.statusCode,
            headers: r.headers, request: request);
      }),
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    api.configureSupabase(
      url: _url,
      anonKey: 'cle-publique',
      client: MockClient((request) async => _json(
          200,
          request.url.path.endsWith('/v_recette_preview')
              ? [
                  for (var i = 0; i < 12; i++)
                    {
                      'recette_id': 'r$i',
                      'titre': 'Tarte $i',
                      'photo': '',
                      'duree_minute': 20,
                      'ingredients': ['farine de blé'],
                      'allergenes': ['gluten'],
                    },
                ]
              : <Object>[])),
      accountClient: client,
    );
  });

  tearDown(() async {
    await api.logout();
    api.configureSupabase(url: '', anonKey: '');
  });

  Future<void> signIn(String name) async {
    final result =
        await api.login(email: '$name@exemple.fr', password: 'secret123');
    expect(result.isSuccess, isTrue, reason: result.error);
  }

  /// Compte connecté sur un appareil qui n'a aucune copie des préférences.
  Future<void> signInWithoutCopy(String name) async {
    await signIn(name);
    await storage.delete(
        key: 'bridge_local_${api.currentUser!.userId}_preferences');
  }

  Future<Object?> copyOf(String id) async {
    final raw = await storage.read(key: 'bridge_local_${id}_preferences');
    return raw == null ? null : jsonDecode(raw);
  }

  group('lecture impossible', () {
    test('sans copie : signalée, pas prise pour « aucune préférence »',
        () async {
      await signInWithoutCopy('ana');
      readsFail = true;
      await expectLater(
          api.getUserPreferences(), throwsA(isA<AccountException>()));
    });

    test('après une lecture réussie : la copie de l\'appareil sert', () async {
      await signInWithoutCopy('ana');
      await api.getUserPreferences();
      readsFail = true;

      final prefs = await api.getUserPreferences();
      expect(prefs.regime, 'vegetarian');
      expect(prefs.allergies, {'gluten'});
    });

    test('après la seule connexion : la copie de l\'appareil sert', () async {
      await signIn('ana');
      readsFail = true;
      expect((await api.getUserPreferences()).allergies, {'gluten'});
    });

    test('« aucune préférence » déjà lue reste une réponse sûre', () async {
      rows[_ana]!.addAll({'regime': null, 'allergies': <String>[]});
      await signIn('ana');
      readsFail = true;
      expect((await api.getUserPreferences()).isEmpty, isTrue);
    });

    test('ligne du compte introuvable : signalée aussi', () async {
      await signInWithoutCopy('ana');
      rows.remove(_ana);
      await expectLater(
          api.getUserPreferences(), throwsA(isA<AccountException>()));
    });

    test('session Supabase disparue : copie, sinon signalée', () async {
      await signIn('ana');
      await client.auth.signOut();
      expect((await api.getUserPreferences()).allergies, {'gluten'});

      await storage.delete(key: 'bridge_local_${_ana}_preferences');
      await expectLater(
          api.getUserPreferences(), throwsA(isA<AccountException>()));
    });
  });

  test('personne de connecté : aucune préférence, aucune requête', () async {
    expect((await api.getUserPreferences()).isEmpty, isTrue);
    expect(requests, isEmpty);
  });

  testWidgets('swipe : sans les allergies, aucune recette n\'est proposée',
      (tester) async {
    await tester.runAsync(() => signInWithoutCopy('ana'));
    readsFail = true;
    await tester.pumpWidget(const MaterialApp(home: TasteSwipePage()));
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();

    expect(find.textContaining('Tarte'), findsNothing);
    expect(find.text('Impossible de charger les recettes. Réessaie.'),
        findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
    await tester.runAsync(api.logout);
  });

  group('enregistrement', () {
    test('accepté : la copie suit', () async {
      await signIn('ana');
      expect(await api.saveUserPreferences(regime: 'vegan', allergies: {'soy'}),
          isTrue);
      expect(await copyOf(_ana), {
        'regime': 'vegan',
        'allergies': ['soy']
      });
    });

    test('refusé : la copie garde ce que le serveur a', () async {
      await signIn('ana');
      writesFail = true;
      expect(
          await api.saveUserPreferences(regime: null, allergies: {}), isFalse);
      readsFail = true;
      expect((await api.getUserPreferences()).allergies, {'gluten'});
    });

    test('session Supabase disparue : pas annoncé comme enregistré', () async {
      await signIn('ana');
      await client.auth.signOut();
      requests.clear();
      expect(
          await api.saveUserPreferences(regime: null, allergies: {}), isFalse);
      expect(requests, isEmpty);
      expect((await api.getUserPreferences()).allergies, {'gluten'});
    });

    test(
        'pendant une lecture lente : l\'ancienne valeur n\'écrase pas la copie',
        () async {
      await signIn('ana');
      final held = heldRead = Completer<void>();
      final reading = api.getUserPreferences();
      await pumpEventQueue();
      await api.saveUserPreferences(regime: 'vegan', allergies: {'soy'});
      readsFail = true; // la relecture qui suit échoue
      held.complete();
      await reading;

      expect(await copyOf(_ana), {
        'regime': 'vegan',
        'allergies': ['soy']
      });
    });
  });

  group('enregistrement partiel', () {
    test('seul ce qui a changé part au serveur', () async {
      await signIn('ana');
      // Allergie ajoutée entre-temps sur un autre appareil.
      rows[_ana]!['allergies'] = ['gluten', 'nuts'];
      expect(
          await api.saveUserPreferences(
              regime: 'vegan', allergies: {'gluten'}, allergiesChanged: false),
          isTrue);
      expect(rows[_ana]!['regime'], 'vegan');
      expect(rows[_ana]!['allergies'], ['gluten', 'nuts']);
    });

    test('la copie garde ce qui n\'a pas été envoyé', () async {
      rows[_ana]!['allergies'] = ['gluten', 'nuts'];
      await signIn('ana');
      await api.saveUserPreferences(
          regime: 'vegan', allergies: {'gluten'}, allergiesChanged: false);
      expect(await copyOf(_ana), {
        'regime': 'vegan',
        'allergies': ['gluten', 'nuts']
      });
    });
  });

  group('modification pendant une lecture lente', () {
    test('objectif : l\'ancien ne revient pas', () async {
      await signIn('ana');
      final held = heldRead = Completer<void>();
      final reading = api.getUserPreferences();
      await pumpEventQueue();
      expect(await api.saveGoal(UserGoal.eatHealthy), isTrue);
      held.complete();
      await reading;
      expect(currentGoal.value, UserGoal.eatHealthy);
    });

    test('pendant l\'écriture sur l\'appareil : le nouveau choix reste',
        () async {
      await signIn('ana');
      rows[_ana]!['prenom'] = 'Anaïs'; // changé ailleurs : session réécrite
      final held = heldWrites['bridge_session_user'] = Completer<void>();
      final reading = api.getUserPreferences();
      await pumpEventQueue();
      await api.saveUserPreferences(
          regime: 'vegetarian', allergies: {'gluten', 'nuts'});
      held.complete();
      expect((await reading).allergies, {'gluten', 'nuts'});
      expect(await copyOf(_ana), {
        'regime': 'vegetarian',
        'allergies': ['gluten', 'nuts']
      });
    });

    test('réponse d\'envoi perdue : la valeur du serveur est relue', () async {
      await signIn('ana');
      final held = heldRead = Completer<void>();
      final reading = api.getUserPreferences();
      await pumpEventQueue();
      writeAnswersLost = true;
      expect(
          await api.saveUserPreferences(
              regime: 'vegetarian', allergies: {'gluten', 'nuts'}),
          isFalse);
      held.complete();
      expect((await reading).allergies, {'gluten', 'nuts'});
    });
  });

  test('reprise de l\'ancien état refusée : la copie garde ses allergies',
      () async {
    state = {
      'preferences': {
        'regime': null,
        'allergies': ['nuts']
      },
    };
    rows[_ana]!.addAll({'regime': null, 'allergies': <String>[]});
    writesFail = true;
    await signIn('ana');
    await api.getUserPreferences();
    expect(await copyOf(_ana), {
      'regime': null,
      'allergies': ['nuts']
    });
  });

  group('déconnexion : la copie est effacée de l\'appareil', () {
    test('bouton « Déconnexion » : régime et allergies, pas les favoris',
        () async {
      await signIn('ana');
      await api.addToFavorites('r1');
      expect(await copyOf(_ana), isNotNull);

      await api.logout();
      expect(await copyOf(_ana), isNull);
      expect(
          await storage.read(key: 'bridge_local_${_ana}_favorites'), isNotNull);
    });

    test('pendant une lecture lente : la réponse ne la recrée pas', () async {
      await signIn('ana');
      final held = heldRead = Completer<void>();
      final reading = api.loadGoal(force: true);
      await pumpEventQueue();
      final leaving = api.logout();
      held.complete();
      await Future.wait<void>([reading, leaving]);
      await pumpEventQueue();
      expect(await copyOf(_ana), isNull);
    });

    test('écriture en cours : elle ne reste pas après la déconnexion',
        () async {
      await signIn('ana');
      final held =
          heldWrites['bridge_local_${_ana}_preferences'] = Completer<void>();
      final reading = api.loadGoal(force: true);
      await pumpEventQueue();
      await api.logout();
      held.complete();
      await reading;
      await pumpEventQueue();
      expect(await copyOf(_ana), isNull);
    });

    test('session expirée, puis connexion d\'un autre compte', () async {
      await signIn('ana');
      await client.auth.signOut();
      await signIn('bob');
      expect(await copyOf(_ana), isNull);
      expect(await copyOf(_bob), isNotNull);
    });

    test('même chose si l\'app n\'a pas rouvert la session d\'Ana', () async {
      await signIn('ana');
      final left = {...disk};
      await api.logout();
      disk.addAll(left);
      await signIn('bob');
      expect(await copyOf(_ana), isNull);
    });

    test('même compte reconnecté sans déconnexion : copie gardée', () async {
      await signIn('ana');
      readsFail = true;
      await signIn('ana');
      expect(await copyOf(_ana), isNotNull);
    });

    test('session expirée, constatée au démarrage', () async {
      await signIn('ana');
      await client.auth.signOut();
      expect(await copyOf(_ana), isNotNull);

      expect(await api.restoreSession(), isFalse);
      expect(await copyOf(_ana), isNull);
    });

    test('reconnexion : la copie est refaite', () async {
      await signIn('ana');
      await api.logout();
      await signIn('ana');
      readsFail = true;
      expect((await api.getUserPreferences()).allergies, {'gluten'});
    });
  });

  group('ancien état pas encore repris', () {
    final legacy = {
      'preferences': {
        'regime': null,
        'allergies': ['soy']
      },
    };

    for (final refused in [false, true]) {
      test(
          'reprise ${refused ? 'refusée' : 'acceptée'} après une déconnexion : '
          'aucune copie ne reste', () async {
        await signIn('ana');
        state = legacy;
        final held = heldWrite = Completer<void>();
        final arriving = api.restoreSession();
        await pumpEventQueue();
        await api.logout();
        writesFail = refused;
        held.complete();
        await arriving;
        await pumpEventQueue();
        expect(disk.keys.where((k) => k.endsWith('_preferences')), isEmpty);
      });
    }

    test('celui d\'Ana n\'empêche pas la copie de Bob', () async {
      state = legacy;
      writesFail = true;
      await signIn('ana');
      await api.logout();
      stateFails = true;
      await signIn('bob');
      rows[_bob]!['allergies'] = ['nuts', 'soy'];
      await api.getUserPreferences();
      expect(await copyOf(_bob), {
        'regime': null,
        'allergies': ['nuts', 'soy']
      });
    });
  });

  group('changement de compte', () {
    test('connexion de Bob en cours : ses allergies ne vont pas chez Ana',
        () async {
      await signIn('ana');
      // Supabase connaît déjà Bob, l'app affiche encore Ana.
      final held = heldRead = Completer<void>();
      final arriving = signIn('bob');
      await pumpEventQueue();
      await api.loadGoal(force: true);
      expect(await copyOf(_ana), {
        'regime': 'vegetarian',
        'allergies': ['gluten']
      });
      held.complete();
      await arriving;
    });

    test('une copie n\'est jamais prêtée à un autre compte', () async {
      await signIn('ana');
      await api.logout();
      await signInWithoutCopy('bob');
      readsFail = true;
      await expectLater(
          api.getUserPreferences(), throwsA(isA<AccountException>()));
    });

    test('pendant une lecture lente : chacun garde ses données', () async {
      await signIn('ana');
      final held = heldRead = Completer<void>();
      final forAna = api.getUserPreferences();
      final rejected = expectLater(forAna, throwsA(isA<AccountException>()));
      await pumpEventQueue();
      await api.logout();
      // Sans copie : rien ne masquerait une réponse reçue pour Ana.
      await signInWithoutCopy('bob');
      final forBob = api.getUserPreferences();
      await pumpEventQueue();
      held.complete();

      await rejected;
      final prefs = await forBob;
      expect(prefs.regime, isNull);
      expect(prefs.allergies, {'nuts'});
      expect(await copyOf(_bob), {
        'regime': null,
        'allergies': ['nuts']
      });
      expect(api.currentUser!.prenom, 'Bob');
      expect(currentGoal.value, isNull, reason: 'objectif de Bob, pas d\'Ana');
    });

    test('objectif lu lentement : pas donné au compte suivant', () async {
      await signIn('ana');
      final held = heldRead = Completer<void>();
      final reading = api.loadGoal(force: true);
      await pumpEventQueue();
      await api.logout();
      await signIn('bob');
      held.complete();
      await reading;
      expect(currentGoal.value, isNull);
    });
  });
}
