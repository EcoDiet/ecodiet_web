import 'package:eco_diet_v0/models/recipe.dart';
import 'package:eco_diet_v0/models/recipe_display.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('recette du compte officiel : pas une recette de membre', () {
    RecipePreview preview({required bool official}) => RecipePreview(
          recipeId: 'r1',
          title: 'Poutine',
          photo: '',
          durationMinutes: 25,
          authorId: 'eco',
          authorOfficial: official,
          authorPseudo: 'ecodiet',
        );
    expect(preview(official: true).byMember, isFalse);
    expect(preview(official: false).byMember, isTrue);
    final card = RecipeDisplayModel.fromPreview(preview(official: true));
    expect(card.authorOfficial, isTrue);
    expect(card.byMember, isFalse);
  });

  test('carte de recette : le pseudo de l\'auteur suit la vignette', () {
    final preview = RecipePreview(
      recipeId: 'u1',
      title: 'Soupe',
      photo: '',
      durationMinutes: 20,
      authorId: 'abc',
      authorPseudo: 'chef_test',
    );
    expect(RecipeDisplayModel.fromPreview(preview).authorPseudo, 'chef_test');
  });
}
