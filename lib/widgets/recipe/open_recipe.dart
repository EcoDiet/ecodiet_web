import 'package:flutter/material.dart';

import '../../models/recipe_display.dart';

/// Ouvre la fiche de [recipe] par-dessus la page.
///
/// « Mes recettes » et la publication ne passent pas par ici : elles n'ont pas
/// de [RecipeDisplayModel] et n'envoient pas `description`.
void openRecipe(BuildContext context, RecipeDisplayModel recipe) {
  Navigator.pushNamed(context, '/recipe', arguments: {
    'id': recipe.id,
    'title': recipe.title,
    'description': recipe.category,
  });
}
