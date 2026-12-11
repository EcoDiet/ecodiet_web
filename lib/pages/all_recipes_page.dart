import 'package:flutter/material.dart';
import '../utils/responsive.dart';
import 'home/recipe_card.dart';
import 'home_page.dart';
import '../utils/app_colors.dart';

class AllRecipesPage extends StatefulWidget {
  final String title;
  final List<RecipeDisplayModel> recipes;

  const AllRecipesPage({
    super.key,
    required this.title,
    required this.recipes,
  });

  @override
  State<AllRecipesPage> createState() => _AllRecipesPageState();
}

class _AllRecipesPageState extends State<AllRecipesPage> {
  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop(context);
    return Scaffold(
      backgroundColor: AppColors.beige,
      appBar: AppBar(
        backgroundColor: AppColors.beige,
        elevation: 0,
        leading: desktop
            ? TextButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back,
                    color: AppColors.green, size: 18),
                label: const Text(
                  'Retour',
                  style: TextStyle(color: AppColors.green, fontSize: 14),
                ),
              )
            : IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: AppColors.green),
                tooltip: 'Retour',
              ),
        leadingWidth: desktop ? 100 : 56,
        title: Text(
          widget.title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.text,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: _buildRecipeGrid(context, desktop),
    );
  }

  Widget _buildRecipeGrid(BuildContext context, bool desktop) {
    final width = MediaQuery.of(context).size.width;
    // Une colonne sur téléphone : à deux, les badges de la carte se
    // chevauchent et les titres sont coupés.
    final crossAxisCount = width >= 1100
        ? 4
        : width >= 850
            ? 3
            : width >= 560
                ? 2
                : 1;
    return GridView.builder(
      padding:
          EdgeInsets.fromLTRB(desktop ? 32 : 16, 16, desktop ? 32 : 16, 32),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: 240,
      ),
      itemCount: widget.recipes.length,
      itemBuilder: (_, i) {
        final recipe = widget.recipes[i];
        // Même carte qu'à l'accueil : notes, score santé, « Pour toi ».
        return RecipeCard(
          key: ValueKey(recipe.id),
          recipe: recipe,
          fillWidth: true,
        );
      },
    );
  }
}
