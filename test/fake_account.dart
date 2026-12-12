import 'dart:convert';

import 'package:eco_diet_v0/pages/home/home_controller.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, AuthFlowType, SupabaseClient;

const fakeAccountId = '11111111-2222-3333-4444-555555555555';

/// Compte connecté à un faux Supabase, sans réseau : pour tester une page
/// entière, avec les parties qui lisent elles-mêmes `EcoDietApi()` (profil
/// public, « Mes recettes », objectif). Personne et données inventées.
///
/// Lecture seulement pour les dossiers et favoris : `EcoDietApi()` enchaîne
/// leurs enregistrements dans une file gardée d'un test à l'autre, qu'un
/// `testWidgets` ne peut pas attendre.
class FakeAccount {
  /// Ligne de la table `utilisateurs`.
  Map<String, dynamic> user = {
    'prenom': 'Camille',
    'nom': 'Martin',
    'pseudo': 'camille',
    'regime': 'vegetarian',
    'allergies': ['gluten', 'nuts'],
    'objectif': 'eat_healthy',
  };

  /// Faux si `utilisateurs` ne répond plus une fois la personne connectée :
  /// préférences illisibles.
  bool preferencesReadable = true;
  bool _signedIn = false;

  /// Document de `user_state` : favoris et dossiers.
  Map<String, dynamic> state = {};

  /// Ligne de `v_profil`, ou `null` sans pseudo public.
  Map<String, dynamic>? publicProfile;

  /// Faux si `v_profil` ne répond plus.
  bool publicProfileReadable = true;

  /// Lignes de `v_recette_preview`.
  List<Map<String, dynamic>> recipes = [];

  /// Lignes de la table `quiz`.
  List<Map<String, dynamic>> quizzes = [];

  /// Faux si `v_recette_preview` ne répond plus.
  bool recipesReadable = true;

  /// Message du refus de `supprimer_recette`, ou `null` si elle accepte.
  String? deleteRefusal;

  /// Requêtes reçues qui modifient des données : « PATCH utilisateurs {…} ».
  final writes = <String>[];

  static String _jwt() {
    String part(Object v) =>
        base64Url.encode(utf8.encode(jsonEncode(v))).replaceAll('=', '');
    return '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({
          'sub': fakeAccountId,
          'role': 'authenticated',
          'exp': 4102444800,
        })}.signature';
  }

  static http.Response _json(int status, Object? body) => http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

  http.Response _answer(http.Request request) {
    final path = request.url.path.split('/').last;
    if (path == 'token') {
      return _json(200, {
        'access_token': _jwt(),
        'token_type': 'bearer',
        'expires_in': 3600,
        'expires_at': 4102444800,
        'refresh_token': 'jeton',
        'user': {
          'id': fakeAccountId,
          'aud': 'authenticated',
          'role': 'authenticated',
          'email': 'camille@exemple.fr',
          'app_metadata': {'provider': 'email'},
          'user_metadata': <String, Object>{},
          'created_at': '2026-12-09T10:00:00Z',
        },
      });
    }
    if (path == 'logout') return http.Response('', 204);
    if (request.method != 'GET') {
      writes.add('${request.method} $path ${request.body}');
      if (path == 'supprimer_recette') {
        final refusal = deleteRefusal;
        if (refusal != null) {
          return _json(400, {'message': refusal, 'code': 'P0001'});
        }
        final id = (jsonDecode(request.body) as Map)['p_recette_id'];
        recipes.removeWhere((r) => r['recette_id'] == id);
      }
      if (path == 'utilisateurs') {
        user.addAll(jsonDecode(request.body) as Map<String, dynamic>);
        return _json(200, [user]);
      }
      return http.Response('', 204);
    }
    return switch (path) {
      'utilisateurs' when _signedIn && !preferencesReadable =>
        _json(500, {'message': 'panne'}),
      'utilisateurs' => _json(200, [user]),
      'v_profil' when !publicProfileReadable =>
        _json(500, {'message': 'panne'}),
      'v_profil' => _json(200, [if (publicProfile != null) publicProfile]),
      'user_state' => _json(200, [
          {'state': state}
        ]),
      'v_recette_preview' when !recipesReadable =>
        _json(500, {'message': 'panne'}),
      'v_recette_preview' => _json(200, recipes),
      'quiz' => _json(200, quizzes),
      _ => _json(200, <Object>[]),
    };
  }

  /// Connecte `EcoDietApi()` à ce compte, jusqu'à la fin du test.
  Future<void> signIn(WidgetTester tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final api = EcoDietApi()..invalidateCatalogCache();
    HomeController.invalidateCache();
    http.Client client() => MockClient((request) async {
          final answer = _answer(request);
          // La bibliothèque lit la requête d'origine dans la réponse.
          return http.Response.bytes(answer.bodyBytes, answer.statusCode,
              headers: answer.headers, request: request);
        });
    api.configureSupabase(
      url: 'https://projet.supabase.test',
      anonKey: 'cle-publique',
      client: client(),
      accountClient: SupabaseClient(
        'https://projet.supabase.test',
        'cle-publique',
        httpClient: client(),
        authOptions: const AuthClientOptions(
          autoRefreshToken: false,
          authFlowType: AuthFlowType.implicit,
        ),
      ),
    );
    addTearDown(() async {
      await tester.runAsync(api.logout);
      api.configureSupabase(url: '', anonKey: '');
    });
    await tester.runAsync(() async {
      final result =
          await api.login(email: 'camille@exemple.fr', password: 'secret123');
      expect(result.isSuccess, isTrue, reason: result.error);
      await api.loadGoal(force: true);
    });
    if (!preferencesReadable) {
      // Sans la copie de l'appareil non plus.
      const storage = FlutterSecureStorage();
      await tester.runAsync(() async {
        for (final key in [...(await storage.readAll()).keys]) {
          if (key.endsWith('_preferences')) await storage.delete(key: key);
        }
      });
    }
    _signedIn = true;
    writes.clear();
  }
}

/// Recette de [fakeAccountId] telle que la vue `v_recette_preview` la donne.
Map<String, dynamic> fakeRecipeRow(String id, String title,
        {String photo = '', int day = 1}) =>
    {
      'recette_id': id,
      'titre': title,
      'photo': photo,
      'duree_minute': 30,
      'temps_bin_id': 2,
      'auteur_id': fakeAccountId,
      'cree_le': '2026-12-0${day}T10:00:00Z',
    };

/// Dossier tel qu'il est gardé dans `user_state`.
Map<String, dynamic> fakeFolder(int id, String label, int color) =>
    {'folder_id': id, 'user_id': fakeAccountId, 'label': label, 'color': color};
