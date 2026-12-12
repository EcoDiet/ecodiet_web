import 'dart:convert';
import 'dart:typed_data';

import 'package:eco_diet_v0/models/taste_profile.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/goal_fit.dart';
import 'package:eco_diet_v0/services/recipe_publisher.dart';
import 'package:eco_diet_v0/services/review_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, AuthFlowType, SupabaseClient;

// Noms français des données : clés gardées sur l'appareil, colonnes et
// paramètres Supabase. Les changer rendrait illisibles les données des comptes
// existants, ou ferait refuser les envois : ils sont écrits ici en toutes
// lettres, quel que soit le nom choisi dans le code.

const _url = 'https://projet.supabase.test';
const _uid = '11111111-2222-3333-4444-555555555555';
const _local = 'bridge_local_$_uid';

String _jwt() {
  String part(Object v) =>
      base64Url.encode(utf8.encode(jsonEncode(v))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({
        'sub': _uid,
        'role': 'authenticated',
        'exp': 4102444800,
      })}.signature';
}

http.Response _json(int status, Object? body) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// Colonnes de `v_recette_preview` lues par l'app, sans valeur par défaut.
const _previewRow = {
  'recette_id': 'r1',
  'titre': 'Curry',
  'photo': 'curry.jpg',
  'duree_minute': 35,
  'temps_bin_id': 2,
  'type_plat': 'plat_principal',
  'regime': 'vegan',
  'ingredients': ['200 g de lentilles'],
  'equipements': ['Poêle'],
  'allergenes': ['lactose', 'gluten'],
  'occasions': ['diner'],
  'auteur_id': _uid,
  'auteur_officiel': true,
  'cree_le': '2026-12-09T10:00:00Z',
  'auteur_pseudo': 'ana',
  'auteur_photo': 'ana.jpg',
  'note_moyenne': 4.5,
  'nb_notes': 3,
  'portions': 4,
};

/// Colonnes de `v_recette_complete` lues par l'app.
const _completeRow = {
  'recette_id': 'r1',
  'titre': 'Curry',
  'photo': 'curry.jpg',
  'etapes': "['Laver', 'Cuire']",
  'duree_minute': 35,
  'temps_bin_id': 2,
  'temps_bin': {
    'temps_bin_id': 2,
    'libelle': '30-45 min',
    'min_minutes': 30,
    'max_minutes': 45,
  },
  'regime': {'regime_id': 3, 'libelle': 'vegan'},
  'type_plat': {'type_plat_id': 5, 'libelle': 'plat_principal'},
  'allergenes': [
    {'allergene_id': 6, 'libelle': 'lactose'},
  ],
  'equipements': [
    {'equipement_id': 2, 'nom_equipement': 'Poêle'},
  ],
  'ingredients': [
    {'ingredient_id': 9, 'nom_ingredient': '200 g de lentilles'},
  ],
  'occasions': [
    {'occasion_id': 4, 'libelle': 'diner'},
  ],
  'auteur_id': _uid,
  'auteur_officiel': true,
  'auteur_pseudo': 'ana',
  'auteur_photo': 'ana.jpg',
  'portions': 4,
  'note_moyenne': 4.5,
  'nb_notes': 3,
  'nb_commentaires': 7,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});

  const storage = FlutterSecureStorage();
  final api = EcoDietApi();
  late List<http.Request> requests;
  late SupabaseClient client;

  /// Vrai : la table `user_state` ne répond plus.
  late bool stateDown;

  Object? bodyOf(String method, String path) => jsonDecode(requests
      .lastWhere((r) => r.method == method && r.url.path == '/rest/v1/$path')
      .body);

  /// Contenu de l'appareil, JSON lu.
  Future<Map<String, Object?>> device() async => {
        for (final e in (await storage.readAll()).entries)
          e.key: jsonDecode(e.value),
      };

  http.Response answer(http.Request request) {
    if (stateDown && request.url.path == '/rest/v1/user_state') {
      return _json(400, {'message': 'panne'});
    }
    final rows = switch (request.url.path) {
      '/auth/v1/token' => {
          'access_token': _jwt(),
          'token_type': 'bearer',
          'expires_in': 3600,
          'expires_at': 4102444800,
          'refresh_token': 'r',
          'user': {
            'id': _uid,
            'aud': 'authenticated',
            'role': 'authenticated',
            'email': 'ana@exemple.fr',
            'app_metadata': <String, Object>{},
            'user_metadata': <String, Object>{},
            'created_at': '2026-12-09T10:00:00Z',
          },
        },
      '/rest/v1/utilisateurs' when request.method == 'GET' => [
          {
            'nom': 'Durand',
            'prenom': 'Ana',
            'pseudo': 'ana',
            'regime': 'vegetarian',
            'allergies': ['gluten'],
            'objectif': 'gain_muscle',
          }
        ],
      '/rest/v1/rpc/publier_recette' => 'r42',
      '/rest/v1/rpc/commenter' => 12,
      final path when path.startsWith('/storage/v1/object/') => {'Key': 'ok'},
      _ => <Object>[],
    };
    return _json(200, rows);
  }

  void configure() {
    requests = [];
    stateDown = false;
    client = SupabaseClient(
      _url,
      'cle-publique',
      httpClient: MockClient((request) async {
        requests.add(request);
        final r = answer(request);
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
      client: MockClient((request) async => _json(200, [
            request.url.path.endsWith('/v_recette_complete')
                ? _completeRow
                : _previewRow,
          ])),
      accountClient: client,
    );
  }

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    configure();
    final result =
        await api.login(email: 'ana@exemple.fr', password: 'secret123');
    expect(result.isSuccess, isTrue, reason: result.error);
    expect(currentGoal.value?.code, 'gain_muscle');
  });

  tearDown(() async {
    await api.logout();
    api.configureSupabase(url: '', anonKey: '');
  });

  group('appareil', () {
    const session = {
      'user_id': _uid,
      'email': 'ana@exemple.fr',
      'nom': 'Durand',
      'prenom': 'Ana',
    };
    const preferences = {
      'regime': 'vegetarian',
      'allergies': ['gluten'],
    };

    test('session, préférences, favoris et dossiers : contenu exact', () async {
      expect(await device(), {
        'bridge_session_user': session,
        '${_local}_preferences': preferences,
      });

      await api.addToFavorites('r1');
      final folder = (await api.createFolder(label: 'Soirs')).data!;
      await api.addRecipeToFolder(folder.folderId!, 'r2');

      const folders = [
        {
          'folder_id': 1,
          'user_id': _uid,
          'label': 'Soirs',
          'color': 0xFFF4A259,
          'recipe_count': 0,
        }
      ];
      expect(await device(), {
        'bridge_session_user': session,
        '${_local}_preferences': preferences,
        '${_local}_favorites': ['r1'],
        '${_local}_folders': folders,
        '${_local}_folder_recipes': {
          '1': ['r2']
        },
      });
      expect(bodyOf('POST', 'user_state'), {
        'user_id': _uid,
        'state': {
          'favorites': ['r1'],
          'folders': folders,
          'folder_recipes': {
            '1': ['r2']
          },
        },
      });
    });

    test('goûts : contenu exact, et relu à l\'identique', () async {
      final at = DateTime.utc(2026, 12, 9, 10, 30);
      final profile = TasteProfile(
        weights: const {'regime:vegan': 0.5, 'duree:rapide': -0.5},
        labels: const {'ing:ail': 'Ail'},
        votes: [SwipeVote('r1', SwipeVerdict.superLike, votedAt: at)],
        pendingFavoriteIds: const {'r1'},
        syncedAt: at,
        updatedAt: at,
      );
      await api.saveTasteProfile(profile);

      const stored = {
        'weights': {'regime:vegan': 0.5, 'duree:rapide': -0.5},
        'labels': {'ing:ail': 'Ail'},
        'votes': [
          {
            'recette_id': 'r1',
            'verdict': 'super_like',
            'poids': 2,
            'voted_at': '2026-12-09T10:30:00.000Z',
          }
        ],
        'pending_favorites': ['r1'],
        'synced_at': '2026-12-09T10:30:00.000Z',
        'updated_at': '2026-12-09T10:30:00.000Z',
      };
      expect((await device())['taste_profile_ana@exemple.fr'], stored);
      expect(TasteProfile.fromJson(stored).toJson(), stored);
    });

    test('session déjà enregistrée : reprise avec ses données', () async {
      await storage.write(
          key: 'bridge_session_user',
          value: jsonEncode({...session, 'nom': 'Martin', 'prenom': 'Zoé'}));
      expect(await api.restoreSession(), isTrue);
      expect(api.currentUser!.nom, 'Martin');
      expect(api.currentUser!.prenom, 'Zoé');
      expect(api.currentUser!.userId, _uid);
      expect(api.currentUser!.email, 'ana@exemple.fr');
    });

    test(
        'favoris et dossiers déjà enregistrés : relus hors connexion, modifiés',
        () async {
      // Serveur des données du compte en panne : seul l'appareil répond.
      stateDown = true;
      Map<String, Object> folder(int id, String label, int color) => {
            'folder_id': id,
            'user_id': _uid,
            'label': label,
            'color': color,
            'recipe_count': 0,
          };
      await storage.write(key: '${_local}_favorites', value: '["r1"]');
      await storage.write(
          key: '${_local}_folders',
          value: jsonEncode([folder(4, 'Soirs', 1), folder(7, 'Midis', 2)]));
      await storage.write(
          key: '${_local}_folder_recipes', value: '{"4":["r1","r2"]}');
      expect(await api.restoreSession(), isTrue);

      expect(await api.getFavoriteIds(), {'r1'});
      expect(
          (await api.getFolders()).map(
              (f) => (f.folderId, f.label, f.color.toARGB32(), f.recipeCount)),
          [(4, 'Soirs', 1, 2), (7, 'Midis', 2, 0)]);
      expect((await api.getRecipesInFolder(4)).single.recetteId, 'r1');

      stateDown = false;
      expect(
          await api.updateFolder(4, newLabel: 'Matins', colorValue: 3), isTrue);
      expect(await api.deleteFolder(7), isTrue);
      expect((await api.createFolder(label: 'Fêtes', colorValue: 5)).isSuccess,
          isTrue);
      expect((await device())['${_local}_folders'],
          [folder(4, 'Matins', 3), folder(8, 'Fêtes', 5)]);
    });

    test('préférences déjà enregistrées : relues hors connexion', () async {
      await storage.write(
          key: '${_local}_preferences',
          value: jsonEncode({
            'regime': 'vegan',
            'allergies': ['nuts'],
          }));
      await client.auth.signOut();
      final read = await api.getUserPreferences();
      expect(read.regime, 'vegan');
      expect(read.allergies, {'nuts'});
    });
  });

  group('envois à Supabase', () {
    test('publication d\'une recette : tous les paramètres', () async {
      final id = await RecipePublisher(client).publish(RecipeDraft(
        titre: 'Curry',
        photo: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]),
        dureeMinute: 35,
        typePlatId: 5,
        regimeId: 3,
        ingredients: const ['200 g de lentilles'],
        etapes: const ['Laver', 'Cuire'],
        portions: 4,
        allergenes: const [6, 7],
        occasions: const [8],
      ));

      expect(id, 'r42');
      final body = Map<String, dynamic>.from(
          bodyOf('POST', 'rpc/publier_recette')! as Map);
      expect(body.remove('p_photo'), startsWith('utilisateurs/$_uid/'));
      expect(body, {
        'p_titre': 'Curry',
        'p_duree_minute': 35,
        'p_type_plat_id': 5,
        'p_regime_id': 3,
        'p_ingredients': ['200 g de lentilles'],
        'p_etapes': ['Laver', 'Cuire'],
        'p_allergenes': [6, 7],
        'p_occasions': [8],
        'p_portions': 4,
      });
    });

    test('suppression d\'une recette', () async {
      await RecipePublisher(client).delete(recetteId: 'r42', photo: '');
      expect(bodyOf('POST', 'rpc/supprimer_recette'), {'p_recette_id': 'r42'});
    });

    test('note et commentaire', () async {
      final reviews = ReviewService(client);
      await reviews.rate('r1', 4);
      expect(bodyOf('POST', 'rpc/noter_recette'),
          {'p_recette_id': 'r1', 'p_note': 4});
      expect(await reviews.addComment('r1', 'Très bon'), 12);
      expect(bodyOf('POST', 'rpc/commenter'),
          {'p_recette_id': 'r1', 'p_texte': 'Très bon'});
    });

    test('profil : objectif, régime, allergies et nom', () async {
      await api.saveGoal(UserGoal.values.first);
      expect(bodyOf('PATCH', 'utilisateurs'),
          {'objectif': UserGoal.values.first.code});
      expect((await api.loadGoal(force: true))?.code, 'gain_muscle');
      await api.saveUserPreferences(regime: 'vegan', allergies: {'nuts'});
      expect(bodyOf('PATCH', 'utilisateurs'), {
        'regime': 'vegan',
        'allergies': ['nuts'],
      });
      await api.updateProfile(nom: 'Martin', prenom: 'Zoé');
      expect(
          bodyOf('PATCH', 'utilisateurs'), {'nom': 'Martin', 'prenom': 'Zoé'});
    });
  });

  group('lecture du catalogue', () {
    test('vignette : chaque colonne arrive dans son champ', () async {
      final preview = (await api.getAllRecettesPreview()).single;
      expect(preview.recetteId, 'r1');
      expect(preview.titre, 'Curry');
      expect(preview.photo, 'curry.jpg');
      expect(preview.dureeMinute, 35);
      expect(preview.tempsBinId, 2);
      expect(preview.typePlatLibelle, 'plat_principal');
      expect(preview.regimeLibelle, 'vegan');
      expect(preview.ingredients, ['200 g de lentilles']);
      expect(preview.equipements, ['Poêle']);
      expect(preview.allergenes, ['lactose', 'gluten']);
      expect(preview.occasions, ['diner']);
      expect(preview.auteurId, _uid);
      expect(preview.auteurOfficiel, isTrue);
      expect(preview.creeLe, DateTime.utc(2026, 12, 9, 10));
      expect(preview.auteurPseudo, 'ana');
      expect(preview.auteurPhoto, 'ana.jpg');
      expect(preview.noteMoyenne, 4.5);
      expect(preview.nbNotes, 3);
      expect(preview.portions, 4);
    });

    test('fiche : chaque colonne arrive dans son champ', () async {
      final complete = (await api.getRecetteComplete('r1'))!;
      expect(complete.recette.recetteId, 'r1');
      expect(complete.recette.titre, 'Curry');
      expect(complete.recette.photo, 'curry.jpg');
      expect(complete.recette.etapes, "['Laver', 'Cuire']");
      expect(complete.recette.dureeMinute, 35);
      expect(complete.recette.tempsBinId, 2);
      expect(complete.tempsBin!.tempsBinId, 2);
      expect(complete.tempsBin!.libelle, '30-45 min');
      expect(complete.tempsBin!.minMinutes, 30);
      expect(complete.tempsBin!.maxMinutes, 45);
      expect(complete.regime!.regimeId, 3);
      expect(complete.regime!.libelle, 'vegan');
      expect(complete.typePlat!.typePlatId, 5);
      expect(complete.typePlat!.libelle, 'plat_principal');
      expect(complete.allergenes.single.allergeneId, 6);
      expect(complete.allergenes.single.libelle, 'lactose');
      expect(complete.equipements.single.equipementId, 2);
      expect(complete.equipements.single.nomEquipement, 'Poêle');
      expect(complete.ingredients.single.ingredientId, 9);
      expect(complete.ingredients.single.nomIngredient, '200 g de lentilles');
      expect(complete.occasions.single.occasionId, 4);
      expect(complete.occasions.single.libelle, 'diner');
      expect(complete.auteurId, _uid);
      expect(complete.auteurOfficiel, isTrue);
      expect(complete.auteurPseudo, 'ana');
      expect(complete.auteurPhoto, 'ana.jpg');
      expect(complete.portions, 4);
      expect(complete.noteMoyenne, 4.5);
      expect(complete.nbNotes, 3);
      expect(complete.nbCommentaires, 7);
    });
  });
}
