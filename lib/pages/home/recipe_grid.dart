import 'package:flutter/material.dart';

import '../../models/recipe_display.dart';
import '../../utils/app_style.dart';
import '../../widgets/recipe/recipe_card.dart';

/// Recettes en grille : accueil et « Voir tout ».
class RecipeGrid extends StatelessWidget {
  const RecipeGrid({
    super.key,
    required this.recipes,
    this.padding = EdgeInsets.zero,
    this.insideScroll = false,
  });

  final List<RecipeDisplayModel> recipes;
  final EdgeInsetsGeometry padding;

  /// Vrai dans une page qui défile déjà : la grille prend toute sa hauteur.
  final bool insideScroll;

  /// Une colonne sur téléphone : à deux, les badges des cartes se
  /// chevauchent et les titres sont coupés.
  static int _columns(double pageWidth) => switch (pageWidth) {
        >= 1100 => 4,
        >= 850 => 3,
        >= 560 => 2,
        _ => 1,
      };

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: insideScroll,
      physics: insideScroll ? const NeverScrollableScrollPhysics() : null,
      padding: padding,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: _columns(MediaQuery.sizeOf(context).width),
        crossAxisSpacing: AppSpacing.m,
        mainAxisSpacing: AppSpacing.m,
        mainAxisExtent: 240,
      ),
      itemCount: recipes.length,
      itemBuilder: (_, i) =>
          RecipeCard(key: ValueKey(recipes[i].id), recipe: recipes[i]),
    );
  }
}
