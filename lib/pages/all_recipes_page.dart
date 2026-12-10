import 'package:flutter/material.dart';
import '../utils/responsive.dart';
import 'home/recipe_card.dart';
import 'home_page.dart';

class AllRecipesPage extends StatefulWidget {
  final String title;
  final List<Recipe> recipes;

  /// Bascule le favori (état local, synchronisation et message éventuel) :
  /// fourni par l'accueil pour que le favori soit enregistré comme ailleurs.
  final ValueChanged<Recipe> onToggleFavorite;

  /// Raison de la recommandation d'une recette (« Lentilles, Lait de
  /// coco »), comme dans « Juste pour vous » à l'accueil.
  final String? Function(String recipeId)? reasonFor;

  const AllRecipesPage({
    super.key,
    required this.title,
    required this.recipes,
    required this.onToggleFavorite,
    this.reasonFor,
  });

  @override
  State<AllRecipesPage> createState() => _AllRecipesPageState();
}

class _AllRecipesPageState extends State<AllRecipesPage> {
  @override
  Widget build(BuildContext context) {
    final desktop = isDesktop(context);
    return Scaffold(
      backgroundColor: const Color(0xFFF5ECD9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF5ECD9),
        elevation: 0,
        leading: desktop
            ? TextButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back, color: Color(0xFF2F6B3F), size: 18),
                label: const Text(
                  'Retour',
                  style: TextStyle(color: Color(0xFF2F6B3F), fontSize: 14),
                ),
              )
            : IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF2F6B3F)),
                tooltip: 'Retour',
              ),
        leadingWidth: desktop ? 100 : 56,
        title: Text(
          widget.title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1F2E1F),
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
      padding: EdgeInsets.fromLTRB(desktop ? 32 : 16, 16, desktop ? 32 : 16, 100),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: 210,
      ),
      itemCount: widget.recipes.length,
      itemBuilder: (_, i) {
        final recipe = widget.recipes[i];
        // Même carte qu'à l'accueil : notes, score santé, « Pour toi ».
        return RecipeCard(
          key: ValueKey(recipe.id),
          recipe: recipe,
          reason: widget.reasonFor?.call(recipe.id),
          onToggleFavorite: () => widget.onToggleFavorite(recipe),
          fillWidth: true,
        );
      },
    );
  }
}
