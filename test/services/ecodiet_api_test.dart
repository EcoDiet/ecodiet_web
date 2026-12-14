import 'dart:convert';

import 'package:eco_diet_v0/models/taste_profile.dart';
import 'package:eco_diet_v0/models/user.dart' show User;
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:logger/logger.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, AuthFlowType, SupabaseClient;

const _url = 'https://projet.supabase.test';
const _uid = '11111111-2222-3333-4444-555555555555';

/// Faux jeton d'accès, au format JWT (Supabase ne le vérifie pas côté app).
String _jwt() {
  String part(Object v) =>
      base64Url.encode(utf8.encode(jsonEncode(v))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({
        'sub': _uid,
        'role': 'authenticated',
        'exp': 4102444800,
      })}.signature';
}

Map<String, dynamic> _user(
        {List<Object> identities = const [
          {
            'id': _uid,
            'user_id': _uid,
            'identity_id': 'i1',
            'provider': 'email'
          }
        ]}) =>
    {
      'id': _uid,
      'aud': 'authenticated',
      'role': 'authenticated',
      'email': 'ana@exemple.fr',
      'app_metadata': {'provider': 'email'},
      'user_metadata': <String, Object>{},
      'created_at': '2026-12-09T10:00:00Z',
      'identities': identities,
    };

Map<String, dynamic> _session() => {
      'access_token': _jwt(),
      'token_type': 'bearer',
      'expires_in': 3600,
      'expires_at': 4102444800,
      'refresh_token': 'jeton-de-renouvellement',
      'user': _user(),
    };

http.Response _json(int status, Object body) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

http.Response _authError(int status, String code) =>
    _json(status, {'error_code': code, 'msg': code});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});

  final api = EcoDietApi();
  late List<http.Request> requests;
  late Map<String, http.Response Function(http.Request)> routes;
  late SupabaseClient client;

  http.Request only(String method, String path) =>
      requests.singleWhere((r) => r.method == method && r.url.path == path);

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    requests = [];
    routes = {
      'POST /auth/v1/logout': (_) => http.Response('', 204),
    };
    client = SupabaseClient(
      _url,
      'cle-publique',
      httpClient: MockClient((request) async {
        requests.add(request);
        final handler = routes['${request.method} ${request.url.path}'];
        final response =
            handler?.call(request) ?? _json(404, {'message': 'inattendu'});
        // La bibliothèque lit la requête d'origine dans la réponse.
        return http.Response.bytes(response.bodyBytes, response.statusCode,
            headers: response.headers, request: request);
      }),
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    api.configureSupabase(
      url: _url,
      anonKey: 'cle-publique',
      client: MockClient((_) async => _json(200, <Object>[])),
      accountClient: client,
    );
  });

  tearDown(() async {
    await api.logout();
    api.configureSupabase(url: '', anonKey: '');
  });

  Future<void> signIn({Map<String, dynamic>? state}) async {
    routes['POST /auth/v1/token'] = (_) => _json(200, _session());
    routes['GET /rest/v1/utilisateurs'] = (_) => _json(200, [
          {
            'nom': 'Durand',
            'prenom': 'Ana',
            'pseudo': 'ana',
            'regime': 'vegetarian',
            'allergies': ['gluten', 'lactose'],
          }
        ]);
    routes['GET /rest/v1/user_state'] = (_) => _json(
        200,
        state == null
            ? <Object>[]
            : [
                {'state': state}
              ]);
    routes['POST /rest/v1/user_state'] = (_) => http.Response('', 201);
    final result =
        await api.login(email: 'Ana@Exemple.fr ', password: 'secret123');
    expect(result.isSuccess, isTrue, reason: result.error);
  }

  group('inscription', () {
    Future<ApiResult<User>> register() => api.register(
          email: 'Ana@Exemple.fr',
          password: 'secret123',
          lastName: 'Durand',
          firstName: 'Ana',
          pseudo: 'ana',
          profile: {'regime': 'vegetarian', 'allergies': 'gluten,lactose'},
        );

    test('profil envoyé à Supabase Auth, sans connecter', () async {
      routes['POST /auth/v1/signup'] = (_) => _json(200, _user());

      final result = await register();

      expect(result.isSuccess, isTrue, reason: result.error);
      expect(result.data!.userId, _uid);
      expect(api.lastSignupNeedsEmailConfirmation, isTrue);
      expect(api.isLoggedIn, isFalse);
      final body = jsonDecode(only('POST', '/auth/v1/signup').body) as Map;
      expect(body['email'], 'ana@exemple.fr');
      expect(body['password'], 'secret123');
      expect(body['data'], {
        'regime': 'vegetarian',
        'allergies': 'gluten,lactose',
        'nom': 'Durand',
        'prenom': 'Ana',
        'pseudo': 'ana',
      });
    });

    test('e-mail déjà inscrit : Supabase le cache, l\'app le détecte',
        () async {
      routes['POST /auth/v1/signup'] =
          (_) => _json(200, _user(identities: const []));
      final result = await register();
      expect(result.error, 'Cet e-mail est déjà inscrit.');
    });

    test('profil refusé par la base : message sur le pseudo', () async {
      routes['POST /auth/v1/signup'] = (_) => _json(500, {
            'code': 500,
            'error_code': 'unexpected_failure',
            'msg': 'Database error saving new user',
          });
      final result = await register();
      expect(result.error, contains('pseudo'));
    });

    test('pseudo : demandé à la fonction pseudo_disponible', () async {
      routes['POST /rest/v1/rpc/pseudo_disponible'] = (_) => _json(200, false);
      expect(await api.isPseudoAvailable(' Ana '), isFalse);
      expect(jsonDecode(only('POST', '/rest/v1/rpc/pseudo_disponible').body),
          {'p_pseudo': 'ana'});
    });
  });

  group('connexion', () {
    test('identifiants invalides', () async {
      routes['POST /auth/v1/token'] =
          (_) => _authError(400, 'invalid_credentials');
      final result = await api.login(email: 'ana@exemple.fr', password: 'x');
      expect(result.error, contains('identifiants invalides'));
      expect(api.isLoggedIn, isFalse);
    });

    test('e-mail pas encore confirmé', () async {
      routes['POST /auth/v1/token'] =
          (_) => _authError(400, 'email_not_confirmed');
      final result = await api.login(email: 'ana@exemple.fr', password: 'x');
      expect(result.error, contains('pas encore confirmée'));
    });

    test('profil et données du compte récupérés', () async {
      await signIn(state: {
        'favorites': ['r1']
      });

      expect(api.currentUser!.userId, _uid);
      expect(api.currentUser!.firstName, 'Ana');
      expect(await api.getFavoriteIds(), contains('r1'));
      final token = only('POST', '/auth/v1/token');
      expect(jsonDecode(token.body)['email'], 'ana@exemple.fr');
      final profile = only('GET', '/rest/v1/utilisateurs');
      expect(profile.url.queryParameters['user_id'], 'eq.$_uid');
      expect(profile.headers['Authorization'], 'Bearer ${_jwt()}');
    });

    test('préférences lues dans le profil', () async {
      await signIn();
      final prefs = await api.getUserPreferences();
      expect(prefs.diet, 'vegetarian');
      expect(prefs.allergies, {'gluten', 'lactose'});
    });

    test('favori ajouté : document envoyé à user_state', () async {
      await signIn();
      requests.clear();

      expect(await api.toggleFavorite('r2', favorite: true), isTrue);

      final upsert = only('POST', '/rest/v1/user_state');
      expect(jsonDecode(upsert.body), {
        'user_id': _uid,
        'state': {
          'favorites': ['r2']
        },
      });
      expect(upsert.headers['Prefer'], contains('merge-duplicates'));
    });

    Map<String, dynamic> lastState() => jsonDecode(requests
        .lastWhere(
            (r) => r.method == 'POST' && r.url.path == '/rest/v1/user_state')
        .body)['state'] as Map<String, dynamic>;

    List<Map<String, dynamic>> profilePatches() => requests
        .where(
            (r) => r.method == 'PATCH' && r.url.path == '/rest/v1/utilisateurs')
        .map((r) => Map<String, dynamic>.from(jsonDecode(r.body) as Map))
        .toList();

    test('dossiers : un envoi refusé par le serveur est signalé', () async {
      await signIn();
      final folder = (await api.createFolder(label: 'Soirs')).data!;
      expect(await api.addRecipeToFolder(folder.folderId!, 'r2'), isTrue);
      routes['POST /rest/v1/user_state'] = (_) => http.Response('panne', 503);

      expect((await api.createFolder(label: 'Midis')).isSuccess, isFalse);
      expect(await api.addRecipeToFolder(folder.folderId!, 'r3'), isFalse);
      expect(await api.removeRecipeFromFolder(folder.folderId!, 'r2'), isFalse);
      expect(
          await api.updateFolder(folder.folderId!, newLabel: 'Midis'), isFalse);
      expect(await api.deleteFolder(folder.folderId!), isFalse);
    });

    test(
        'favori refusé : rien ne reste sur l\'appareil, la lecture n\'envoie '
        'rien', () async {
      await signIn();
      expect(await api.toggleFavorite('r1', favorite: true), isTrue);
      routes['POST /rest/v1/user_state'] = (_) => http.Response('panne', 503);
      expect(await api.toggleFavorite('r2', favorite: true), isFalse);
      expect(await api.toggleFavorite('r1', favorite: false), isFalse);
      routes['POST /rest/v1/user_state'] = (_) => http.Response('', 201);
      requests.clear();

      expect(await api.getFavoriteIds(), {'r1'},
          reason: 'l\'écran a dit « Pas enregistré »');
      await api.getFavorites();
      expect(
          requests.where((r) => r.url.path == '/rest/v1/user_state'), isEmpty,
          reason: 'une lecture n\'écrit rien');

      // Relance de l'app : l'appareil n'a pas gardé r2.
      expect(await api.restoreSession(), isTrue);
      expect(await api.getFavoriteIds(), {'r1'});
    });

    test('deux favoris coup sur coup, le premier refusé : le second reste',
        () async {
      await signIn();
      var posts = 0;
      routes['POST /rest/v1/user_state'] = (_) =>
          ++posts == 1 ? http.Response('panne', 503) : http.Response('', 201);

      final results = await Future.wait([
        api.toggleFavorite('r1', favorite: true),
        api.toggleFavorite('r2', favorite: true)
      ]);

      expect(results, [isFalse, isTrue]);
      expect(await api.getFavoriteIds(), {'r2'});
      expect(lastState()['favorites'], ['r2']);
    });

    test('dossiers refusés : la liste reste celle du serveur', () async {
      await signIn();
      final folder = (await api.createFolder(label: 'Soirs')).data!;
      routes['POST /rest/v1/user_state'] = (_) => http.Response('panne', 503);
      await api.createFolder(label: 'Midis');
      await api.addRecipeToFolder(folder.folderId!, 'r2');
      await api.updateFolder(folder.folderId!, newLabel: 'Matins');
      await api.deleteFolder(folder.folderId!);
      routes['POST /rest/v1/user_state'] = (_) => http.Response('', 201);

      expect((await api.getFolders()).map((f) => f.label), ['Soirs']);
      expect(await api.toggleFavorite('r9', favorite: true), isTrue);
      expect(lastState()['folders'], hasLength(1));
      expect(
          lastState()['folder_recipes'] ?? const <String, dynamic>{}, isEmpty);
    });

    test('dossiers : un envoi accepté est confirmé', () async {
      await signIn();
      final folder = (await api.createFolder(label: 'Soirs')).data!;

      expect(await api.addRecipeToFolder(folder.folderId!, 'r2'), isTrue);
      expect(lastState()['folder_recipes'], {
        '${folder.folderId}': ['r2']
      });
    });

    test('préférences et nom : une seule source, la table utilisateurs',
        () async {
      await signIn();
      routes['PATCH /rest/v1/utilisateurs'] = (_) => _json(200, <Object>[]);
      requests.clear();

      expect(
          await api
              .saveUserPreferences(diet: 'vegetarian', allergies: {'gluten'}),
          isTrue);
      final result = await api.updateProfile(firstName: 'Anna', lastName: 'L');
      expect(result.isSuccess, isTrue);
      expect(api.currentUser!.firstName, 'Anna');

      expect(profilePatches(), [
        {
          'regime': 'vegetarian',
          'allergies': ['gluten']
        },
        {'nom': 'L', 'prenom': 'Anna'},
      ]);
      // Plus de copie dans user_state.
      expect(
          requests.where((r) => r.url.path == '/rest/v1/user_state'), isEmpty);
    });

    test('profil refusé par Supabase : l\'app le dit au lieu de « enregistré »',
        () async {
      await signIn();
      routes['PATCH /rest/v1/utilisateurs'] =
          (_) => _json(500, {'message': 'panne'});

      expect(
          await api.saveUserPreferences(diet: 'vegan', allergies: {}), isFalse);
      final result = await api.updateProfile(firstName: 'Zoé');
      expect(result.isSuccess, isFalse);
      expect(api.currentUser!.firstName, 'Ana');
    });

    test('anciennes copies de user_state : reprises une fois dans utilisateurs',
        () async {
      routes['PATCH /rest/v1/utilisateurs'] = (_) => _json(200, <Object>[]);
      await signIn(state: {
        'favorites': ['r1'],
        'preferences': {
          'regime': 'vegan',
          'allergies': ['soy']
        },
        'identity': {'nom': 'L', 'prenom': 'Anna'},
      });

      expect(profilePatches(), [
        {
          'regime': 'vegan',
          'allergies': ['soy']
        },
        {'nom': 'L', 'prenom': 'Anna'},
      ]);
      expect(api.currentUser!.firstName, 'Anna');
      expect(lastState(), {
        'favorites': ['r1']
      });
      final prefs = await api.getUserPreferences();
      expect(prefs.diet, 'vegetarian',
          reason: 'la base fait foi une fois la reprise faite');
    });

    test('reprise impossible (panne) : les anciennes copies sont gardées',
        () async {
      routes['PATCH /rest/v1/utilisateurs'] =
          (_) => _json(500, {'message': 'panne'});
      await signIn(state: {
        'preferences': {'regime': 'vegan', 'allergies': <String>[]},
      });
      requests.clear();

      await api.toggleFavorite('r2', favorite: true);
      expect(lastState(), {
        'favorites': ['r2'],
        'preferences': {'regime': 'vegan', 'allergies': <String>[]},
      });
    });

    test('accueil : objectif et préférences lus en une seule requête',
        () async {
      await signIn();
      requests.clear();
      await Future.wait([api.loadGoal(force: true), api.getUserPreferences()]);
      expect(
          requests.where((r) =>
              r.method == 'GET' && r.url.path == '/rest/v1/utilisateurs'),
          hasLength(1));
    });

    test(
        'compte vide sur le serveur : les données de l\'appareil y sont '
        'envoyées', () async {
      await signIn();
      await api.toggleFavorite('r3', favorite: true);
      await api.logout();
      requests.clear();

      await signIn();

      expect(
          jsonDecode(only('POST', '/rest/v1/user_state').body)['state']
              ['favorites'],
          ['r3']);
    });

    test('données du compte illisibles : la connexion réussit quand même',
        () async {
      routes['POST /auth/v1/token'] = (_) => _json(200, _session());
      routes['GET /rest/v1/utilisateurs'] = (_) => _json(200, [
            {'nom': 'Durand', 'prenom': 'Ana'}
          ]);
      routes['GET /rest/v1/user_state'] = (_) => http.Response('panne', 503);

      final result =
          await api.login(email: 'ana@exemple.fr', password: 'secret123');

      expect(result.isSuccess, isTrue, reason: result.error);
    });

    test('favoris : recettes lues dans le catalogue', () async {
      api.configureSupabase(
        url: _url,
        anonKey: 'cle-publique',
        client: MockClient((_) async => _json(200, [
              {'recette_id': 'r1', 'titre': 'Curry', 'duree_minute': 30},
              {
                'recette_id': 'r2',
                'titre': 'Soupe',
                'photo': 's.jpg',
                'duree_minute': 15
              },
            ])),
        accountClient: client,
      );
      await signIn(state: {
        'favorites': ['r2']
      });

      final favorites = await api.getFavorites();

      expect(favorites.single.title, 'Soupe');
      expect(favorites.single.photo, 's.jpg');
      expect(favorites.single.durationMinutes, 15);
    });

    test('déconnexion : session Supabase fermée', () async {
      await signIn();
      await api.logout();
      expect(api.isLoggedIn, isFalse);
      expect(client.auth.currentSession, isNull);
      expect(
          requests.where((r) => r.url.path == '/auth/v1/logout'), isNotEmpty);
    });

    test('reprise de session refusée si la session Supabase a disparu',
        () async {
      await signIn();
      await client.auth.signOut();
      expect(await api.restoreSession(), isFalse);
      expect(api.isLoggedIn, isFalse);
    });

    test('reprise de session acceptée tant que la session est ouverte',
        () async {
      await signIn();
      expect(await api.restoreSession(), isTrue);
      expect(api.currentUser!.userId, _uid);
    });

    test('nom changé sur un autre appareil : repris à la relecture du profil',
        () async {
      await signIn();
      routes['GET /rest/v1/utilisateurs'] = (_) => _json(200, [
            {'nom': 'Martin', 'prenom': 'Zoé', 'regime': 'vegetarian'}
          ]);

      // Relance de l'app : identité lue sur l'appareil, puis profil relu
      // (préférences de l'accueil), sans requête de plus.
      expect(await api.restoreSession(), isTrue);
      requests.clear();
      await api.getUserPreferences();

      expect(api.currentUser!.firstName, 'Zoé');
      expect(api.currentUser!.lastName, 'Martin');
      expect(requests.where((r) => r.url.path == '/rest/v1/utilisateurs'),
          hasLength(1));
      // La copie de l'appareil suit : une relance hors connexion garde Zoé.
      expect(await api.restoreSession(), isTrue);
      expect(api.currentUser!.firstName, 'Zoé');
    });

    test('profil sans nom (lecture partielle) : le nom connu est gardé',
        () async {
      await signIn();
      routes['GET /rest/v1/utilisateurs'] = (_) => _json(200, [
            {'regime': 'vegan'}
          ]);
      await api.loadGoal(force: true);
      expect(api.currentUser!.firstName, 'Ana');
    });

    test('plus de déconnexion après 2 heures : la session Supabase fait foi',
        () async {
      await signIn();
      // Ancienne date d'activité laissée par une version précédente.
      await const FlutterSecureStorage().write(
          key: 'bridge_session_last_activity',
          value: DateTime.utc(2020).toIso8601String());
      expect(await api.restoreSession(), isTrue);
      await api.logout();
      expect(
          await const FlutterSecureStorage()
              .read(key: 'bridge_session_last_activity'),
          isNull);
    });
  });

  group('goûts', () {
    final at = DateTime.utc(2026, 12, 9, 10, 30);
    final onboarding = TasteProfile(votes: [
      SwipeVote('r1', SwipeVerdict.like, votedAt: at),
      SwipeVote('r2', SwipeVerdict.dislike, votedAt: at),
    ]);

    test(
        'votes de l\'inscription : gardés sur l\'appareil, envoyés à la '
        'première connexion', () async {
      // Inscription : pas encore de session, rien ne part.
      final saved = await api.saveTasteProfile(onboarding,
          email: 'ana@exemple.fr', userId: _uid, source: 'onboarding');
      expect(saved.needsSync, isTrue);
      expect(
          requests.where((r) => r.url.path == '/rest/v1/user_swipe'), isEmpty);

      await signIn();
      routes['GET /rest/v1/v_user_swipe_courant'] =
          (_) => _json(200, <Object>[]);
      routes['POST /rest/v1/user_swipe'] = (_) => http.Response('', 201);

      final profile = await api.getTasteProfile();

      expect(profile!.needsSync, isFalse);
      final upsert = only('POST', '/rest/v1/user_swipe');
      expect(upsert.url.queryParameters['on_conflict'],
          'user_id,recette_id,voted_at');
      expect(upsert.headers['Prefer'], contains('ignore-duplicates'));
      expect(jsonDecode(upsert.body), [
        {
          'recette_id': 'r1',
          'verdict': 'like',
          'poids': 1,
          'voted_at': '2026-12-09T10:30:00.000Z',
          'user_id': _uid,
          'source': 'swipe',
        },
        {
          'recette_id': 'r2',
          'verdict': 'dislike',
          'poids': -1,
          'voted_at': '2026-12-09T10:30:00.000Z',
          'user_id': _uid,
          'source': 'swipe',
        },
      ]);
    });

    test('votes du serveur retrouvés sur un nouvel appareil', () async {
      await signIn();
      routes['GET /rest/v1/v_user_swipe_courant'] = (_) => _json(200, [
            {
              'recette_id': 'r3',
              'verdict': 'super_like',
              'poids': 2,
              'voted_at': '2026-12-08T18:00:00+00:00',
            }
          ]);

      final profile = await api.getTasteProfile();

      expect(profile!.votes.single.recipeId, 'r3');
      expect(profile.votes.single.verdict, SwipeVerdict.superLike);
      expect(profile.needsSync, isFalse);
      final read = only('GET', '/rest/v1/v_user_swipe_courant');
      expect(read.url.queryParameters['user_id'], 'eq.$_uid');
      expect(
          requests.where((r) => r.url.path == '/rest/v1/user_swipe'), isEmpty);
    });

    test('plus de 1000 votes sur le serveur : tous relus', () async {
      await signIn();
      final votes = [
        for (var i = 0; i < 1500; i++)
          {
            'recette_id': 'r$i',
            'verdict': 'like',
            'poids': 1,
            'voted_at': '2026-12-08T18:00:00+00:00',
          }
      ];
      // Comme Supabase (max_rows = 1000) : jamais plus de 1000 lignes.
      routes['GET /rest/v1/v_user_swipe_courant'] = (r) {
        final q = r.url.queryParameters;
        final offset = int.tryParse(q['offset'] ?? '') ?? 0;
        final limit = int.tryParse(q['limit'] ?? '') ?? 1000;
        final end =
            (offset + (limit < 1000 ? limit : 1000)).clamp(0, votes.length);
        return _json(200,
            offset >= votes.length ? <Object>[] : votes.sublist(offset, end));
      };

      final profile = await api.getTasteProfile();

      expect(profile!.votes, hasLength(1500));
      expect(
          requests
              .where((r) => r.url.path == '/rest/v1/v_user_swipe_courant')
              .map((r) => r.url.queryParameters['order']),
          everyElement('recette_id.asc.nullslast'),
          reason: 'ordre stable d\'une page à l\'autre');
    });

    test('nouveaux votes enregistrés tout de suite une fois connecté',
        () async {
      await signIn();
      routes['POST /rest/v1/user_swipe'] = (_) => http.Response('', 201);

      final saved = await api.saveTasteProfile(onboarding, source: 'swipe');

      expect(saved.needsSync, isFalse);
      final rows = jsonDecode(only('POST', '/rest/v1/user_swipe').body) as List;
      expect(rows.map((r) => r['source']), everyElement('swipe'));
    });

    test('envoi refusé : les votes restent à envoyer', () async {
      await signIn();
      routes['POST /rest/v1/user_swipe'] =
          (_) => _json(409, {'message': 'refusé'});
      final saved = await api.saveTasteProfile(onboarding);
      expect(saved.needsSync, isTrue);
    });
  });

  group('quiz', () {
    test('score enregistré pour la personne connectée', () async {
      await signIn();
      routes['POST /rest/v1/user_quiz_score'] = (_) => http.Response('', 201);

      expect(await api.saveQuizScore(7, 2, 3), isTrue);

      expect(jsonDecode(only('POST', '/rest/v1/user_quiz_score').body), {
        'user_id': _uid,
        'quiz_id': 7,
        'score': 2,
        'total_questions': 3,
      });
    });

    test('sans connexion : rien n\'est envoyé', () async {
      expect(await api.saveQuizScore(7, 2, 3), isFalse);
      expect(requests, isEmpty);
    });
  });

  group('mot de passe oublié', () {
    test('bouton proposé', () {
      expect(api.canResetPassword, isTrue);
    });

    test('demande du lien', () async {
      routes['POST /auth/v1/recover'] = (_) => _json(200, <String, Object>{});
      expect(await api.requestPasswordReset(' Ana@Exemple.fr'), isNull);
      expect(jsonDecode(only('POST', '/auth/v1/recover').body)['email'],
          'ana@exemple.fr');
    });

    test('nouveau mot de passe enregistré, puis déconnexion', () async {
      routes['POST /auth/v1/verify'] = (_) => _json(200, _session());
      routes['PUT /auth/v1/user'] = (_) => _json(200, _user());

      expect(
          await api.confirmPasswordReset('hash-du-lien', 'nouveau123'), isNull);

      final verify = jsonDecode(only('POST', '/auth/v1/verify').body) as Map;
      expect(verify['type'], 'recovery');
      expect(verify['token_hash'], 'hash-du-lien');
      expect(jsonDecode(only('PUT', '/auth/v1/user').body)['password'],
          'nouveau123');
      expect(client.auth.currentSession, isNull);
    });

    test('lien expiré', () async {
      routes['POST /auth/v1/verify'] = (_) => _authError(403, 'otp_expired');
      expect(await api.confirmPasswordReset('vieux', 'nouveau123'),
          'Lien invalide ou expiré.');
    });

    test('déconnexion en panne : tracée sans recopier la réponse du serveur',
        () async {
      routes['POST /auth/v1/verify'] = (_) => _json(200, _session());
      routes['PUT /auth/v1/user'] = (_) => _json(200, _user());
      routes['POST /auth/v1/logout'] =
          (_) => http.Response('ana@exemple.fr', 500);
      final traces = <LogEvent>[];
      Logger.addLogListener(traces.add);
      addTearDown(() => Logger.removeLogListener(traces.add));

      expect(await api.confirmPasswordReset('hash', 'nouveau123'), isNotNull);

      expect(traces.single.message, startsWith('confirmPasswordReset'));
      expect('${traces.single.error}', contains('500'));
      expect('${traces.single.error}', isNot(contains('ana@')));
    });
  });
}
