import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/favorites_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApi implements EcoDietApi {
  bool loggedIn = false;
  bool saves = true;
  Set<String> stored = {};
  final List<String> toggled = [];

  @override
  bool get isLoggedIn => loggedIn;

  @override
  Future<Set<String>> getFavoriteIds() async => {...stored};

  @override
  Future<bool> toggleFavorite(String recetteId, {bool? favorite}) async {
    toggled.add('${favorite == true ? '+' : '-'}$recetteId');
    return saves;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  setUp(() => FavoritesService().clear());

  test('hors session : le favori n\'est ni affiché ni envoyé', () async {
    final api = _FakeApi();

    expect(await FavoritesService().setFavorite('r1', true, api), isFalse);
    expect(FavoritesService().isFavorite('r1'), isFalse);
    expect(api.toggled, isEmpty);
  });

  test('avec session : bascule immédiate et enregistrement', () async {
    final api = _FakeApi()..loggedIn = true;

    final saving = FavoritesService().setFavorite('r1', true, api);
    expect(FavoritesService().isFavorite('r1'), isTrue);
    expect(await saving, isTrue);
    expect(FavoritesService().isFavorite('r1'), isTrue);
    expect(api.toggled, ['+r1']);
  });

  test('envoi refusé : le cœur revient à son état d\'avant', () async {
    final api = _FakeApi()
      ..loggedIn = true
      ..saves = false;
    FavoritesService().replaceAll({'r1'});
    var notified = 0;
    void listener() => notified++;
    FavoritesService().addListener(listener);
    addTearDown(() => FavoritesService().removeListener(listener));

    expect(await FavoritesService().setFavorite('r1', false, api), isFalse);
    expect(FavoritesService().isFavorite('r1'), isTrue);
    expect(notified, 2); // retrait affiché, puis annulé

    expect(await FavoritesService().setFavorite('r2', true, api), isFalse);
    expect(FavoritesService().isFavorite('r2'), isFalse);
  });

  test('replaceAll : les favoris du compte remplacent l\'affichage', () {
    FavoritesService().replaceAll({'a', 'b'});
    FavoritesService().replaceAll({'b', 'c'});
    expect(FavoritesService().ids, {'b', 'c'});
    expect(FavoritesService().count, 2);
  });

  test('ensureLoaded : lit le compte une seule fois', () async {
    final api = _FakeApi()
      ..loggedIn = true
      ..stored = {'r1'};
    await FavoritesService().ensureLoaded(api);
    expect(FavoritesService().ids, {'r1'});

    api.stored = {'r2'};
    await FavoritesService().ensureLoaded(api);
    expect(FavoritesService().ids, {'r1'});

    FavoritesService().clear(); // déconnexion : relu au prochain besoin
    await FavoritesService().ensureLoaded(api);
    expect(FavoritesService().ids, {'r2'});
  });

  test('addFavorites : ajoute ceux qui manquent, rend ceux refusés', () async {
    final api = _FakeApi()..loggedIn = true;
    FavoritesService().replaceAll({'r1'});

    expect(await FavoritesService().addFavorites(['r1', 'r2'], api), isEmpty);
    expect(api.toggled, ['+r2']);

    api.saves = false;
    expect(await FavoritesService().addFavorites(['r3'], api), {'r3'});
    expect(FavoritesService().ids, {'r1', 'r2'});
  });
}
