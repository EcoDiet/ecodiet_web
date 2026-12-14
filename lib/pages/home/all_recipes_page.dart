import 'package:flutter/material.dart';

import '../../models/recipe_display.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/responsive.dart';
import '../../widgets/app_button.dart';
import 'recipe_grid.dart';

/// « Voir tout » : toutes les recettes d'une partie de l'accueil.
class AllRecipesPage extends StatelessWidget {
  const AllRecipesPage({super.key, required this.title, required this.recipes});

  final String title;
  final List<RecipeDisplayModel> recipes;

  @override
  Widget build(BuildContext context) {
    final side = isDesktop(context) ? AppSpacing.xxl : AppSpacing.l;
    return Scaffold(
      backgroundColor: AppColors.beige,
      appBar: AppBar(
        backgroundColor: AppColors.beige,
        scrolledUnderElevation: 0,
        // Sur iPhone et Mac, Flutter le centrerait.
        centerTitle: false,
        leadingWidth: AppBackButton.leadingWidth(context),
        leading: Center(
            child: AppBackButton(onPressed: () => Navigator.pop(context))),
        title: Text(title, style: AppTextStyles.largeTitle),
      ),
      body: RecipeGrid(
        recipes: recipes,
        padding: EdgeInsets.fromLTRB(side, AppSpacing.l, side, AppSpacing.xxl),
      ),
    );
  }
}
