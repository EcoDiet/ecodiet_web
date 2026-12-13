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
    final desktop = isDesktop(context);
    final side = desktop ? AppSpacing.xxl : AppSpacing.l;
    void back() => Navigator.pop(context);
    return Scaffold(
      backgroundColor: AppColors.beige,
      appBar: AppBar(
        backgroundColor: AppColors.beige,
        scrolledUnderElevation: 0,
        leadingWidth: desktop ? 136 : 56,
        leading: Center(
          child: desktop
              ? AppButton.quiet(
                  label: 'Retour',
                  icon: Icons.arrow_back_rounded,
                  onPressed: back)
              : AppIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Retour',
                  color: AppColors.green,
                  onPressed: back),
        ),
        title: Text(title, style: AppTextStyles.largeTitle),
      ),
      body: RecipeGrid(
        recipes: recipes,
        padding: EdgeInsets.fromLTRB(side, AppSpacing.l, side, AppSpacing.xxl),
      ),
    );
  }
}
