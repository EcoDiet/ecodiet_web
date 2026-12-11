import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/favorites_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApi implements EcoDietApi {
  bool loggedIn = false;
  final List<String> toggled = [];

  @override
  bool get isLoggedIn => loggedIn;

  @override
  Future<bool> toggleFavorite(String recetteId, {bool? favorite}) async {
    toggled.add(recetteId);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

FavoriteRecipe _recipe() => FavoriteRecipe(
      id: 'r1',
      title: 'Salade',
      category: 'Entrée',
      duration: '10 min',
      imageUrl: '',
    );

void main() {
  setUp(() => FavoritesService().clear());

  test('hors session : le favori n\'est ni affiché ni envoyé', () async {
    final api = _FakeApi();

    expect(await FavoritesService().setFavorite(_recipe(), true, api), isFalse);
    expect(FavoritesService().isFavorite('r1'), isFalse);
    expect(api.toggled, isEmpty);
  });

  test('avec session : bascule immédiate et enregistrement', () async {
    final api = _FakeApi()..loggedIn = true;

    expect(await FavoritesService().setFavorite(_recipe(), true, api), isTrue);
    expect(FavoritesService().isFavorite('r1'), isTrue);
    expect(api.toggled, ['r1']);
  });
}
