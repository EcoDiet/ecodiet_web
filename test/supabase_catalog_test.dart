import 'dart:convert';

import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/supabase_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _url = 'https://projet.supabase.test';

http.Response _json(int status, Object body) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

const _previewRows = [
  {
    'recette_id': 'r1',
    'titre': 'Épinards crémeux',
    'photo': 'r1.jpg',
    'duree_minute': 20,
    'temps_bin_id': 1,
    'type_plat': null,
    'regime': 'vegetarian',
    'ingredients': ['épinard', 'crème'],
    'equipements': ['Poêle'],
    'allergenes': ['lactose'],
    'occasions': <String>[],
  },
  {
    'recette_id': 'r2',
    'titre': 'Marinade pour poulet',
    'photo': 'r2.jpg',
    'duree_minute': 45,
    'temps_bin_id': 2,
    'type_plat': 'plat_principal',
    'regime': 'carnivore',
    'ingredients': ['poulet', 'citron'],
    'equipements': <String>[],
    'allergenes': <String>[],
    'occasions': ['barbecue'],
  },
];

const _completeRow = {
  'recette_id': 'r1',
  'titre': 'Épinards crémeux',
  'photo': 'r1.jpg',
  'etapes': "['Laver', 'Cuire']",
  'duree_minute': 20,
  'temps_bin_id': 1,
  'temps_bin': {
    'temps_bin_id': 1,
    'libelle': '<30min',
    'min_minutes': 0,
    'max_minutes': 29,
  },
  'ingredients': [
    {'ingredient_id': 4, 'nom_ingredient': 'crème'},
    {'ingredient_id': 9, 'nom_ingredient': 'épinard'},
  ],
  'equipements': [
    {'equipement_id': 2, 'nom_equipement': 'Poêle'},
  ],
  'allergenes': [
    {'allergene_id': 6, 'libelle': 'lactose'},
  ],
  'occasions': <Object>[],
  'regime': {'regime_id': 4, 'libelle': 'vegetarian'},
  'type_plat': null,
};

const _quiz = {
  'quiz_id': 7,
  'title': 'Bases de nutrition',
  'description': 'Trois questions',
  'image_url': null,
  'difficulty': 1,
};

const _questions = [
  {
    'question_id': 21,
    'quiz_id': 7,
    'question_text': 'Quel macronutriment est le plus énergétique ?',
    'explanation': 'Les lipides : environ 9 kcal par gramme.',
    'order_index': 1,
    // Volontairement dans le désordre : l'app les remet dans l'ordre.
    'quiz_option': [
      {
        'option_id': 3,
        'question_id': 21,
        'option_text': 'Lipides',
        'is_correct': true,
        'order_index': 3,
      },
      {
        'option_id': 1,
        'question_id': 21,
        'option_text': 'Glucides',
        'is_correct': false,
        'order_index': 1,
      },
      {
        'option_id': 2,
        'question_id': 21,
        'option_text': 'Protéines',
        'is_correct': false,
        'order_index': 2,
      },
    ],
  },
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final api = EcoDietApi();
  late List<http.Request> requests;

  setUp(() {
    requests = [];
    api.configureDataBridge(
        enabled: true, baseUrl: 'https://bridge.example.test');
    api.configureSupabase(
      url: '$_url/',
      anonKey: 'cle-publique',
      client: MockClient((request) async {
        requests.add(request);
        final view = request.url.path.replaceFirst('/rest/v1/', '');
        if (view == 'v_recette_preview') return _json(200, _previewRows);
        if (view == 'v_recette_complete' &&
            request.url.queryParameters['recette_id'] == 'eq.r1') {
          return _json(200, [_completeRow]);
        }
        if (view == 'v_recette_complete') return _json(200, <Object>[]);
        if (view == 'quiz' && request.url.queryParameters['quiz_id'] == null) {
          return _json(200, [_quiz]);
        }
        if (view == 'quiz') {
          return _json(
              200,
              request.url.queryParameters['quiz_id'] == 'eq.7'
                  ? [_quiz]
                  : <Object>[]);
        }
        if (view == 'quiz_question') return _json(200, _questions);
        return _json(404, {'message': 'inattendu'});
      }),
    );
  });

  tearDown(() => api.configureSupabase(url: '', anonKey: ''));

  test('accueil : tout le catalogue en une requête, avec la clé publique',
      () async {
    final previews = await api.getAllRecettesPreview();

    expect(previews.map((p) => p.recetteId), ['r1', 'r2']);
    final first = previews.first;
    expect(first.titre, 'Épinards crémeux');
    expect(first.regimeLibelle, 'vegetarian');
    expect(first.typePlatLibelle, isNull);
    expect(first.ingredients, ['épinard', 'crème']);
    expect(first.allergenes, ['lactose']);
    expect(previews.last.occasions, ['barbecue']);

    expect(requests, hasLength(1));
    final request = requests.single;
    expect(request.url.path, '/rest/v1/v_recette_preview');
    expect(request.url.queryParameters['order'], 'recette_id');
    expect(request.headers['apikey'], 'cle-publique');
    expect(request.headers.containsKey('Authorization'), isFalse);
  });

  test('accueil : le catalogue est gardé en cache entre deux appels', () async {
    await api.getAllRecettesPreview();
    await api.getAllRecettesPreview();
    expect(requests, hasLength(1));
  });

  test('filtres : les ingrédients viennent du catalogue, triés', () async {
    final ingredients = await api.getAllIngredients();
    expect(ingredients.map((i) => i.nomIngredient),
        ['citron', 'crème', 'poulet', 'épinard']);
  });

  test('fiche : lue dans v_recette_complete et convertie', () async {
    final complete = await api.getRecetteComplete('r1');

    expect(complete, isNotNull);
    expect(complete!.recette.titre, 'Épinards crémeux');
    expect(complete.recette.etapes, "['Laver', 'Cuire']");
    expect(complete.tempsBin?.libelle, '<30min');
    expect(
        complete.ingredients.map((i) => i.nomIngredient), ['crème', 'épinard']);
    expect(complete.equipements.single.nomEquipement, 'Poêle');
    expect(complete.allergenes.single.libelle, 'lactose');
    expect(complete.regime?.libelle, 'vegetarian');
    expect(complete.typePlat, isNull);
    expect(requests.single.url.queryParameters['recette_id'], 'eq.r1');
  });

  test('photos : servies par le bucket recettes de Supabase', () {
    expect(recetteImageUrl('r1.jpg'),
        '$_url/storage/v1/object/public/recettes/r1.jpg');
    expect(recetteImageUrl('https://ailleurs.test/x.jpg'),
        'https://ailleurs.test/x.jpg');
  });

  test('sans adresse ou sans clé : catalogue et photos restent sur le bridge',
      () {
    api.configureSupabase(url: _url, anonKey: ' ');
    expect(api.usesSupabaseCatalog, isFalse);
    expect(recetteImageUrl('r1.jpg'), '${kGcpImageBaseUrl}r1.jpg');
  });

  group('quiz', () {
    test('liste des quiz pour l\'accueil', () async {
      final quizzes = await api.getAllQuizzes();
      expect(quizzes.single.quizId, 7);
      expect(quizzes.single.title, 'Bases de nutrition');
      expect(requests.single.url.queryParameters['order'], 'quiz_id');
    });

    test('un quiz par son numéro', () async {
      expect((await api.getQuizById(7))?.title, 'Bases de nutrition');
      expect(await api.getQuizById(99), isNull);
    });

    test('questions et réponses en une requête, réponses dans l\'ordre',
        () async {
      final questions = await api.getQuizQuestions(7);

      final question = questions.single;
      expect(question.questionText,
          'Quel macronutriment est le plus énergétique ?');
      expect(question.options.map((o) => o.optionText),
          ['Glucides', 'Protéines', 'Lipides']);
      expect(question.correctAnswerIndex, 2);
      final query = requests.single.url.queryParameters;
      expect(query['select'], '*,quiz_option(*)');
      expect(query['quiz_id'], 'eq.7');
      expect(query['quiz_option.order'], 'order_index');
    });

    test('sans Supabase : pas de quiz, comme avant', () async {
      api.configureSupabase(url: '', anonKey: '');
      expect(await api.getAllQuizzes(), isEmpty);
      expect(await api.getQuizQuestions(7), isEmpty);
      expect(requests, isEmpty);
    });
  });

  group('SupabaseCatalog', () {
    SupabaseCatalog catalog(http.Response Function(http.Request) reply) =>
        SupabaseCatalog(
          url: _url,
          anonKey: 'cle',
          client: MockClient((r) async => reply(r)),
        );

    test('erreur du serveur : null, pour laisser le bridge prendre le relais',
        () async {
      final c = catalog((_) => _json(500, {'message': 'panne'}));
      expect(await c.previewRows(), isNull);
      expect(await c.recetteRow('r1'), isNull);
    });

    test('recette inconnue : null', () async {
      final c = catalog((_) => _json(200, <Object>[]));
      expect(await c.recetteRow('absente'), isNull);
    });

    // Simule l'API qui coupe chaque réponse à `maxRows` lignes, comme
    // `max_rows` de Supabase, sur un catalogue de `total` recettes.
    http.Response paged(http.Request r,
        {required int total, required int maxRows}) {
      final offset = int.parse(r.url.queryParameters['offset'] ?? '0');
      final limit = int.parse(r.url.queryParameters['limit'] ?? '$maxRows');
      final end = [offset + limit, offset + maxRows, total]
          .reduce((a, b) => a < b ? a : b);
      final rows = [
        for (var i = offset; i < end; i++) {'recette_id': 'r$i'}
      ];
      return http.Response.bytes(
        utf8.encode(jsonEncode(rows)),
        end < total ? 206 : 200,
        headers: {
          'content-type': 'application/json; charset=utf-8',
          'content-range':
              rows.isEmpty ? '*/$total' : '$offset-${end - 1}/$total',
        },
      );
    }

    test('catalogue de plus de max_rows recettes : toutes les pages sont lues',
        () async {
      final requests = <http.Request>[];
      final c = catalog((r) {
        requests.add(r);
        return paged(r, total: 2345, maxRows: 1000);
      });
      final rows = await c.previewRows();
      expect(rows, hasLength(2345));
      expect(rows!.map((e) => e['recette_id']).toSet(), hasLength(2345));
      expect(requests, hasLength(3));
      expect(requests.map((r) => r.url.queryParameters['offset']),
          ['0', '1000', '2000']);
      expect(
          requests.every((r) => r.url.queryParameters['order'] == 'recette_id'),
          isTrue);
      expect(requests.first.headers['Prefer'], 'count=exact');
    });

    test('max_rows plus petit que la page demandée : le total sert de repère',
        () async {
      final c = catalog((r) => paged(r, total: 250, maxRows: 100));
      expect(await c.previewRows(), hasLength(250));
    });

    test('une page en erreur : null, jamais un catalogue partiel', () async {
      var calls = 0;
      final c = catalog((r) {
        calls++;
        return calls == 1
            ? paged(r, total: 1500, maxRows: 1000)
            : _json(500, {'message': 'panne'});
      });
      expect(await c.previewRows(), isNull);
    });
  });
}
