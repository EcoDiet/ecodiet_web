import 'package:eco_diet_v0/models/recette.dart';
import 'package:eco_diet_v0/models/home_models.dart';
import 'package:eco_diet_v0/services/social_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pseudo : même règle que la base', () {
    for (final ok in [
      'chef_test',
      'Marie.L',
      'abc',
      'a' * 30,
      'cuisine_2026'
    ]) {
      expect(pseudoFormatError(ok), isNull, reason: ok);
      expect(pseudoPattern.hasMatch(ok), isTrue, reason: ok);
    }
    expect(pseudoFormatError(''), 'Choisis un pseudo.');
    expect(pseudoFormatError('ab'), '3 caractères au moins.');
    expect(pseudoFormatError('a' * 31), '30 caractères au plus.');
    for (final bad in ['Jean Dupont', 'chéf', 'chef-test', '@chef', 'chef!']) {
      expect(pseudoFormatError(bad), isNotNull, reason: bad);
    }
  });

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

  test('recette du compte officiel : pas une recette de membre', () {
    RecettePreview preview({required bool officiel}) => RecettePreview(
          recetteId: 'r1',
          titre: 'Poutine',
          photo: '',
          dureeMinute: 25,
          tempsBinId: 1,
          auteurId: 'eco',
          auteurOfficiel: officiel,
          auteurPseudo: 'ecodiet',
        );
    expect(preview(officiel: true).isUserRecipe, isFalse);
    expect(preview(officiel: false).isUserRecipe, isTrue);
    final card = RecipeDisplayModel.fromPreview(preview(officiel: true));
    expect(card.authorOfficial, isTrue);
    expect(card.byMember, isFalse);
  });

  test('carte de recette : le pseudo de l\'auteur suit la vignette', () {
    final preview = RecettePreview(
      recetteId: 'u1',
      titre: 'Soupe',
      photo: '',
      dureeMinute: 20,
      tempsBinId: 1,
      auteurId: 'abc',
      auteurPseudo: 'chef_test',
    );
    expect(RecipeDisplayModel.fromPreview(preview).authorPseudo, 'chef_test');
  });
}
