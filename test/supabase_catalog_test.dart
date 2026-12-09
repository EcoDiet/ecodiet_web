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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final api = EcoDietApi();
  late List<http.Request> requests;

  setUp(() {
    requests = [];
    api.configureDataBridge(enabled: true, baseUrl: 'https://bridge.example.test');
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
    expect(complete.ingredients.map((i) => i.nomIngredient),
        ['crème', 'épinard']);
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
  });
}
