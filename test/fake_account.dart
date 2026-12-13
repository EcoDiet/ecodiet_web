import 'dart:async';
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
/// public, « Mes recettes », objectif, avis). Personne et données inventées.
///
/// Enregistrer un dossier ou un favori demande des précautions : `EcoDietApi()`
/// enchaîne ces envois dans une file gardée d'un test à l'autre, qui n'avance
/// pas dans l'horloge simulée d'un `testWidgets`. Créer `EcoDietApi()` au
/// début de `main` et toucher le cœur dans `runAsync` (`feed_page_test.dart`).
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

  /// Autres membres : lignes de `v_profil`, par identifiant. Les compteurs
  /// d'abonnés et d'abonnements suivent [follows] s'ils ne sont pas donnés.
  Map<String, Map<String, dynamic>> members = {};

  /// Abonnements de tout le monde, du plus récent au plus ancien.
  List<({String follower, String followed})> follows = [];

  /// Faux si `abonnements` ne répond plus.
  bool followsReadable = true;

  /// Faux si la base refuse de s'abonner ou de se désabonner.
  bool acceptsFollows = true;

  /// Lignes de `v_recette_preview`.
  List<Map<String, dynamic>> recipes = [];

  /// Lignes de la table `quiz`.
  List<Map<String, dynamic>> quizzes = [];

  /// Lignes de `quiz_question`, chacune avec ses réponses (`quiz_option`).
  List<Map<String, dynamic>> quizQuestions = [];

  /// Faux si `quiz_question` ne répond plus.
  bool quizQuestionsReadable = true;

  /// Faux si `v_recette_preview` ne répond plus.
  bool recipesReadable = true;

  /// Lignes de `v_recette_complete`.
  List<Map<String, dynamic>> recipeDetails = [];

  /// Avis de la recette ouverte : ligne de `recette_stats`, sa propre note
  /// et lignes de `commentaires`.
  Map<String, dynamic>? ratingStats;
  int? myRating;
  List<Map<String, dynamic>> comments = [];

  /// Commentaires déjà signalés par cette personne.
  Set<int> reported = {};

  /// Faux si les avis ne répondent plus.
  bool reviewsReadable = true;

  /// Message du refus d'une note, d'un commentaire ou d'un signalement.
  String? reviewRefusal;

  /// Message du refus de `supprimer_recette`, ou `null` si elle accepte.
  String? deleteRefusal;

  /// Code du refus de la connexion (`invalid_credentials`…), ou `null`.
  String? loginRefusal;

  /// Réponses retenues tant que ce `Completer` n'est pas terminé.
  Completer<void>? hold;

  /// Faux si la base refuse d'enregistrer les favoris et les dossiers.
  bool acceptsState = true;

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
      final refusal = loginRefusal;
      if (refusal != null) {
        return _json(400, {'error_code': refusal, 'msg': refusal});
      }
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
      if (const {'noter_recette', 'commenter', 'signaler_commentaire'}
          .contains(path)) {
        final refusal = reviewRefusal;
        if (refusal != null) {
          return _json(400, {'message': refusal, 'code': '42501'});
        }
        return _json(200, _review(path, jsonDecode(request.body) as Map));
      }
      if (path == 'commentaires') {
        final id = int.parse(
            request.url.queryParameters['commentaire_id']!.substring(3));
        final before = comments.length;
        comments.removeWhere((c) => c['commentaire_id'] == id);
        return _json(200, [
          if (comments.length < before) {'commentaire_id': id},
        ]);
      }
      if (path == 'user_state' && !acceptsState) {
        return _json(500, {'message': 'panne'});
      }
      if (path == 'abonnements') return _changeFollow(request);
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
      'v_profil' => _json(200, _profileRows(request)),
      'abonnements' when !followsReadable => _json(500, {'message': 'panne'}),
      'abonnements' => _json(200, _followRows(request)),
      'user_state' => _json(200, [
          {'state': state}
        ]),
      'v_recette_preview' when !recipesReadable =>
        _json(500, {'message': 'panne'}),
      'v_recette_preview' => _json(200, recipes),
      'v_recette_complete' when !recipesReadable =>
        _json(500, {'message': 'panne'}),
      'v_recette_complete' => _json(200, recipeDetails),
      'recette_stats' ||
      'notes_recette' ||
      'commentaires' ||
      'signalements' when !reviewsReadable =>
        _json(500, {'message': 'panne'}),
      'recette_stats' => _json(200, [if (ratingStats != null) ratingStats]),
      'notes_recette' => _json(200, [
          if (myRating != null) {'note': myRating},
        ]),
      'commentaires' => _json(200, comments),
      'signalements' => _json(200, [
          for (final id in reported) {'commentaire_id': id},
        ]),
      'quiz' => _json(200, quizzes),
      'quiz_question' when !quizQuestionsReadable =>
        _json(500, {'message': 'panne'}),
      'quiz_question' => _json(200, quizQuestions),
      _ => _json(200, <Object>[]),
    };
  }

  /// Valeur du filtre `colonne=eq.valeur`, ou `null`.
  static String? _filter(http.Request request, String column) =>
      request.url.queryParameters[column]?.replaceFirst('eq.', '');

  List<Object?> _profileRows(http.Request request) {
    final row = members[_filter(request, 'user_id')] ?? publicProfile;
    if (row == null) return const [];
    final id = row['user_id'];
    return [
      {
        'nb_abonnes': follows.where((f) => f.followed == id).length,
        'nb_abonnements': follows.where((f) => f.follower == id).length,
        ...row,
      },
    ];
  }

  /// Abonnements demandés : les identifiants suivis ou, avec `abonne:profils`
  /// et `suivi:profils`, les profils des deux listes.
  List<Object?> _followRows(http.Request request) {
    final columns = request.url.queryParameters['select'] ?? '';
    final follower = _filter(request, 'abonne_id');
    final followed = _filter(request, 'suivi_id');
    return [
      for (final f in follows)
        if ((follower == null || f.follower == follower) &&
            (followed == null || f.followed == followed))
          if (columns.startsWith('abonne:'))
            {'abonne': members[f.follower] ?? publicProfile}
          else if (columns.startsWith('suivi:'))
            {'suivi': members[f.followed] ?? publicProfile}
          else
            {'suivi_id': f.followed},
    ];
  }

  /// S'abonne (`POST`) ou se désabonne (`DELETE`).
  http.Response _changeFollow(http.Request request) {
    if (!acceptsFollows) {
      return _json(403, {'message': 'refus', 'code': '42501'});
    }
    if (request.method == 'DELETE') {
      follows.remove((
        follower: _filter(request, 'abonne_id')!,
        followed: _filter(request, 'suivi_id')!,
      ));
    } else {
      final body = jsonDecode(request.body) as Map;
      follows.insert(
          0, (follower: fakeAccountId, followed: body['suivi_id'] as String));
    }
    return http.Response('', 204);
  }

  /// Note, commente ou signale, comme les fonctions de la base.
  Object? _review(String function, Map<dynamic, dynamic> params) {
    switch (function) {
      case 'noter_recette':
        final stats = ratingStats ?? {'nb_notes': 0, 'somme_notes': 0};
        final rating = params['p_note'] as int?;
        ratingStats = {
          'nb_notes': (stats['nb_notes'] as int) +
              (rating == null ? 0 : 1) -
              (myRating == null ? 0 : 1),
          'somme_notes':
              (stats['somme_notes'] as int) + (rating ?? 0) - (myRating ?? 0),
        };
        myRating = rating;
        return null;
      case 'commenter':
        final id = comments.length + 100;
        comments.insert(
            0,
            fakeComment(id, params['p_texte'] as String,
                author: fakeAccountId, pseudo: 'camille'));
        return id;
      default:
        reported.add(params['p_commentaire_id'] as int);
        return null;
    }
  }

  /// Branche `EcoDietApi()` sur ce faux Supabase jusqu'à la fin du test, sans
  /// connecter personne.
  void connect(WidgetTester tester) {
    FlutterSecureStorage.setMockInitialValues({});
    final api = EcoDietApi()..invalidateCatalogCache();
    HomeController.invalidateCache();
    http.Client client() => MockClient((request) async {
          // Déjà terminé : ne plus l'attendre. Sa réponse resterait dans
          // l'horloge simulée du test, et la déconnexion finale avec elle.
          final pending = hold;
          if (pending != null && !pending.isCompleted) await pending.future;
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
  }

  /// Connecte `EcoDietApi()` à ce compte, jusqu'à la fin du test.
  Future<void> signIn(WidgetTester tester) async {
    connect(tester);
    final api = EcoDietApi();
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

/// Question d'un quiz ; [answers] dans l'ordre affiché, [correct] la position
/// de la bonne, ou `null` sans bonne réponse.
Map<String, dynamic> fakeQuizQuestion(int id, String text, List<String> answers,
        {required int? correct, String? explanation}) =>
    {
      'question_id': id,
      'quiz_id': 7,
      'question_text': text,
      'explanation': explanation,
      'order_index': id,
      'quiz_option': [
        for (final (i, answer) in answers.indexed)
          {
            'option_id': id * 10 + i,
            'question_id': id,
            'option_text': answer,
            'is_correct': i == correct,
            'order_index': i,
          },
      ],
    };

/// Commentaire tel que la table `commentaires` le donne.
Map<String, dynamic> fakeComment(int id, String text,
        {String author = 'lea', String pseudo = 'lea', bool hidden = false}) =>
    {
      'commentaire_id': id,
      'recette_id': 'r1',
      'auteur_id': author,
      'texte': text,
      'cree_le': '2026-11-03T10:00:00Z',
      'masque': hidden,
      'profils': {'pseudo': pseudo, 'photo': null},
    };

/// Fiche complète telle que la vue `v_recette_complete` la donne.
Map<String, dynamic> fakeRecipeDetailsRow({String? author = 'eco'}) => {
      'recette_id': 'r1',
      'titre': 'Nouilles sautées',
      'photo': '',
      'etapes': "['Cuire', 'Servir']",
      'duree_minute': 20,
      'temps_bin_id': 1,
      'ingredients': [
        {'ingredient_id': 1, 'nom_ingredient': '200 g de lentilles'},
        {'ingredient_id': 2, 'nom_ingredient': '2 carottes'},
      ],
      'equipements': <Object>[],
      'allergenes': [
        {'allergene_id': 1, 'libelle': 'gluten'},
      ],
      'occasions': <Object>[],
      'regime': {'regime_id': 4, 'libelle': 'vegetarian'},
      'type_plat': {'type_plat_id': 1, 'libelle': 'plat_principal'},
      'auteur_id': author,
      'auteur_pseudo': 'Ecodiet',
      'auteur_officiel': true,
      'portions': 2,
    };
