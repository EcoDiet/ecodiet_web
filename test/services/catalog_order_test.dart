import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/services/ecodiet_api.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_account.dart';

// Ordre des recettes d'un auteur, du fil et des suggestions : de la plus
// récente à la plus ancienne, celles sans date à la fin.

Map<String, dynamic> _row(String id, String? date, {String author = 'lea'}) => {
      ...fakeRecipeRow(id, id),
      'auteur_id': author,
      'cree_le': date,
    };

void main() {
  final api = EcoDietApi();

  testWidgets('de la plus récente à la plus ancienne, sans date à la fin',
      (tester) async {
    final account = FakeAccount()
      ..recipes = [
        _row('sans date 1', null),
        _row('ancienne', '2026-11-03T10:00:00Z'),
        _row('récente', '2026-12-09T10:00:00Z'),
        _row('sans date 2', null),
        _row('entre les deux', '2026-12-01T10:00:00Z'),
        _row('à moi', '2026-12-10T10:00:00Z', author: fakeAccountId),
      ]
      ..follows = [(follower: fakeAccountId, followed: 'lea')];
    await account.signIn(tester);

    const expected = [
      'récente',
      'entre les deux',
      'ancienne',
      'sans date 1',
      'sans date 2',
    ];
    for (final (name, read)
        in <(String, Future<List<RecipePreview>> Function())>[
      ('auteur', () => api.getRecipesByAuthor('lea')),
      ('fil', api.getFollowingFeed),
      ('suggestions', api.getRecentMemberRecipes),
    ]) {
      final recipes = await tester.runAsync(read);
      expect([for (final r in recipes!) r.title], expected, reason: name);
    }
  });
}
