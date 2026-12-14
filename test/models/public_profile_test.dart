import 'package:eco_diet_v0/models/public_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('profil lu depuis la vue v_profil', () {
    final p = PublicProfile.fromRow({
      'user_id': 'u1',
      'pseudo': 'chef_test',
      'bio': null,
      'photo': '  ',
      'nb_abonnes': 3,
      'nb_abonnements': 0,
      'nb_recettes': 2,
    });
    expect(p.pseudo, 'chef_test');
    expect(p.bio, '');
    expect(p.photo, isNull);
    expect(p.followerCount, 3);
    expect(p.recipeCount, 2);
    expect(p.official, isFalse);
    expect(
        PublicProfile.fromRow({
          'user_id': 'eco',
          'pseudo': 'ecodiet',
          'nb_recettes': 300,
          'officiel': true,
        }).official,
        isTrue);
  });
}
