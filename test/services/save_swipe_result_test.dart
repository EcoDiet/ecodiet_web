import 'package:eco_diet_v0/models/recipe_display.dart';
import 'package:eco_diet_v0/models/taste_profile.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:eco_diet_v0/services/favorites_service.dart';
import 'package:eco_diet_v0/services/taste_session.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApi implements EcoDietApi {
  bool saves = true;
  final List<String> toggled = [];
  TasteProfile? saved;

  @override
  bool get isLoggedIn => true;

  @override
  Future<bool> toggleFavorite(String recipeId, {required bool favorite}) async {
    toggled.add(recipeId);
    return saves;
  }

  @override
  Future<TasteProfile> saveTasteProfile(TasteProfile profile,
      {String? email, String? userId, String source = 'swipe'}) async {
    saved = profile;
    return profile;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final _catalog = [
  for (final id in ['r1', 'r2'])
    RecipeDisplayModel(
      id: id,
      title: 'Recette $id',
      category: 'plat principal',
      ingredients: const ['tomate'],
      durationMinutes: 20,
    ),
];

const _votes = [
  SwipeVote('r1', SwipeVerdict.superLike),
  SwipeVote('r2', SwipeVerdict.like),
];

void main() {
  setUp(() => FavoritesService().clear());

  test('connecté : les coups de cœur deviennent des favoris', () async {
    final api = _FakeApi();
    await saveSwipeResult(api, _catalog, _votes);

    expect(api.toggled, ['r1']);
    expect(FavoritesService().isFavorite('r1'), isTrue);
    expect(api.saved!.pendingFavoriteIds, isEmpty);
  });

  test('envoi refusé : le coup de cœur reste en attente, sans cœur affiché',
      () async {
    final api = _FakeApi()..saves = false;
    await saveSwipeResult(api, _catalog, _votes);

    expect(FavoritesService().isFavorite('r1'), isFalse);
    expect(api.saved!.pendingFavoriteIds, {'r1'});
  });
}
