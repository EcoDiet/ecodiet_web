import 'package:eco_diet_v0/services/recipe_filtering.dart';
import 'package:eco_diet_v0/services/recipe_text.dart';
import 'package:eco_diet_v0/utils/text_labels.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stripQuotesAndSpaces', () {
    expect(stripQuotesAndSpaces('  """Plat"  du   jour" '), 'Plat du jour');
  });

  test('normalizeTypeLabel', () {
    expect(
        normalizeTypeLabel(' Plat-Principal_Chaud '), 'plat principal chaud');
    expect(normalizeTypeLabel('Apperitif'), 'aperitif');
  });

  test('libellé de filtre sans accents, libellé affiché avec accents', () {
    expect(asciiFilterLabel(' "Crème  fraîche" '), 'Creme fraiche');
    expect(displayLabel(' "Crème  fraîche" '), 'Crème fraîche');
  });

  test('première lettre en majuscule ou en minuscule', () {
    expect(capitalizeFirst('lettres A'), 'Lettres A');
    expect(uncapitalizeFirst('Lettres A'), 'lettres A');
    expect(uncapitalizeFirst('3 caractères'), '3 caractères');
    expect(uncapitalizeFirst(''), '');
  });

  test('joinFrench', () {
    expect(joinFrench([]), '');
    expect(joinFrench(['la photo']), 'la photo');
    expect(joinFrench(['a', 'b', 'c']), 'a, b et c');
  });
}
