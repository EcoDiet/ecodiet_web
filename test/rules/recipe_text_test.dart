import 'package:eco_diet_v0/rules/recipe_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatDuration', () {
    expect(formatDuration(45), '45 min');
    expect(formatDuration(60), '1h');
    expect(formatDuration(95), '1h 35min');
  });

  test('difficultyLabel selon la durée', () {
    expect(difficultyLabel(10), 'Facile');
    expect(difficultyLabel(30), 'Moyen');
    expect(difficultyLabel(31), 'Difficile');
  });

  test('parseInstructions découpe un tableau d étapes', () {
    const raw = "['Couper les légumes', 'Cuire 10 minutes']";
    expect(parseSteps(raw), ['Couper les légumes', 'Cuire 10 minutes']);
    expect(parseSteps('   '), isEmpty);
  });

  group('fixMojibake', () {
    test('répare un encodage simple ou double', () {
      expect(fixMojibake('CrÃ¨me brÃ»lÃ©e'), 'Crème brûlée');
      expect(fixMojibake('ÃƒÂ©tape'), 'étape');
      expect(fixMojibake('Å“uf'), 'œuf');
      expect(fixMojibake('Ã  la poÃªle'), 'à la poêle');
      expect(fixMojibake('Ã\u00A0 la'), 'à la'); // espace insécable intacte
    });

    test('ponctuation typographique ramenée à sa forme simple', () {
      expect(fixMojibake('lâ€™huile'), "l'huile");
      expect(fixMojibake('â€¢ Ã©tape'), '- étape');
    });

    test('un texte correct reste intact', () {
      for (final s in ['Pâtes à la crème', 'Bœuf', 'Ça va ?', 'Été 2024']) {
        expect(fixMojibake(s), s);
      }
    });
  });

  test('parseInstructions retire « Étape n » et « Préparation »', () {
    expect(
      parseSteps('Préparation\nÉtape 1 Couper\nÃ©tape 2 Cuire'),
      ['Couper', 'Cuire'],
    );
  });

  test('frenchRecipeText : apostrophes perdues et virgule décimale', () {
    expect(frenchRecipeText('0.5 verre deau'), "0,5 verre d'eau");
    expect(frenchRecipeText('moutarde à lancienne'), "moutarde à l'ancienne");
    expect(frenchRecipeText('2 cuillères d huile dolive'),
        "2 cuillères d'huile d'olive");
    expect(frenchRecipeText('12.5 cl de vin blanc'), '12,5 cl de vin blanc');
    // « l » suivi d'une espace est un litre : on n'y touche pas.
    expect(frenchRecipeText('1 l huile'), '1 l huile');
    // Mots qui commencent normalement par d ou l : inchangés.
    expect(frenchRecipeText('du lait, des dattes, la louche'),
        'du lait, des dattes, la louche');
  });

  test('listes de tags : quantité, soulignés et accents', () {
    expect(recipeTagList(['1 hachoir', '2 casseroles', '1 hachoir']),
        ['Hachoir', 'Casseroles']);
    expect(recipeTagList(['fruits_a_coque', 'oeuf', 'celeri']),
        ['Fruits à coque', 'Œuf', 'Céleri']);
    expect(recipeTagList(const []), isEmpty);
  });
}
