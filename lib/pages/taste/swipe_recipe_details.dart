import 'package:flutter/material.dart';

import '../../models/recipe_display.dart';
import '../../rules/ingredient_display.dart';
import '../../rules/recipe_filtering.dart';
import '../../rules/recipe_text.dart';
import '../../rules/taste_logic.dart';
import '../../services/ecodiet_api.dart';
import '../../utils/app_log.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_pill.dart';
import '../../widgets/recipe/recipe_lists.dart';
import '../../widgets/recipe/recipe_photo.dart';
import '../../widgets/section_title.dart';

/// Charge les étapes de préparation d'une recette (vide si indisponibles).
typedef StepsLoader = Future<List<String>> Function(String recipeId);

/// Étapes lues via l'API (même source que la page recette).
Future<List<String>> loadRecipeSteps(String recipeId) async {
  final complete = await EcoDietApi().getRecipeDetails(recipeId);
  return parseSteps(complete?.recipe.steps ?? '');
}

/// « Profil » déroulé d'une recette pendant le swipe : photo, chiffres clés,
/// ingrédients avec quantités, préparation, ustensiles, allergènes et
/// occasions. Les boutons de vote restent sous la fiche.
class SwipeRecipeDetails extends StatefulWidget {
  final RecipeDisplayModel recipe;
  final VoidCallback onCollapse;
  final StepsLoader loadSteps;

  /// Hauteur disponible pour la fiche (règle la taille de la photo).
  final double availableHeight;

  const SwipeRecipeDetails({
    super.key,
    required this.recipe,
    required this.onCollapse,
    this.loadSteps = loadRecipeSteps,
    this.availableHeight = 560,
  });

  @override
  State<SwipeRecipeDetails> createState() => _SwipeRecipeDetailsState();
}

class _SwipeRecipeDetailsState extends State<SwipeRecipeDetails> {
  late final Future<List<String>> _steps =
      widget.loadSteps(widget.recipe.id).catchError(_withoutSteps);

  /// Étapes illisibles : le reste de la fiche suffit pour voter.
  List<String> _withoutSteps(Object error, StackTrace stack) {
    appLog.w('Étapes non chargées', error: error, stackTrace: stack);
    return const [];
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.recipe;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          CustomScrollView(
            slivers: [
              // Photo proportionnelle à la hauteur disponible : sur un petit
              // écran, la fiche garde de la place pour le contenu.
              SliverToBoxAdapter(
                child: SizedBox(
                  height: (widget.availableHeight * 0.3).clamp(90.0, 180.0),
                  child: RecipePhoto(imageUrl: r.imageUrl, leafSize: 52),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.all(AppSpacing.l),
                // Sans numéro par élément : il réunirait un titre et son
                // contenu pour les lecteurs d'écran.
                sliver: SliverList.list(
                  addSemanticIndexes: false,
                  children: _content(r),
                ),
              ),
            ],
          ),
          Positioned(
            top: AppSpacing.m,
            right: AppSpacing.m,
            child: AppButton.onDark(
                label: 'Réduire',
                icon: Icons.keyboard_arrow_down_rounded,
                onPressed: widget.onCollapse),
          ),
        ],
      ),
    );
  }

  List<Widget> _content(RecipeDisplayModel r) {
    final ingredients = recipeIngredientLines(r.ingredients);
    final utensils = recipeTagList(r.utensils);
    final allergens = recipeTagList(r.allergens);
    final category = recipeTagList([r.category]).join();
    final minutes = r.durationMinutes ?? 0;
    return [
      Semantics(
        header: true,
        child: Text(r.title, style: AppTextStyles.largeTitle),
      ),
      const SizedBox(height: AppSpacing.s),
      _pills([
        if (category.isNotEmpty && category != 'Recette')
          AppPill(label: category),
        AppPill.orange(
            label: tasteFeatureLabel('regime:${recipeDietLevel(r).name}')),
        for (final occasion in recipeTagList(r.occasions))
          AppPill.neutral(label: occasion),
      ]),
      const SizedBox(height: AppSpacing.l),
      RecipeFacts([
        (
          Icons.access_time_rounded,
          'Temps',
          minutes > 0 ? formatDuration(minutes) : '—'
        ),
        (
          Icons.signal_cellular_alt_rounded,
          'Difficulté',
          minutes > 0 ? difficultyLabel(minutes) : '—'
        ),
        (
          Icons.shopping_basket_outlined,
          'Ingrédients',
          '${ingredients.length}'
        ),
      ]),
      if (ingredients.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.l),
        RecipeItemList('Ingrédients', ingredients),
      ],
      const SizedBox(height: AppSpacing.l),
      FutureBuilder<List<String>>(
        future: _steps,
        builder: (context, snap) => _preparation(
            snap.connectionState == ConnectionState.done
                ? snap.data ?? const []
                : null),
      ),
      if (utensils.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.l),
        const SectionTitle('Ustensiles'),
        _pills([for (final u in utensils) AppPill.neutral(label: u)]),
      ],
      const SizedBox(height: AppSpacing.l),
      const SectionTitle('Allergènes'),
      if (allergens.isEmpty)
        Text('Aucun allergène majeur signalé.', style: AppTextStyles.detail)
      else
        _pills([
          for (final a in allergens)
            AppPill.red(icon: Icons.warning_amber_rounded, label: a),
        ]),
    ];
  }

  Widget _pills(List<Widget> pills) =>
      Wrap(spacing: AppSpacing.s, runSpacing: AppSpacing.s, children: pills);

  /// [steps] : `null` pendant la lecture, vide si elles sont indisponibles.
  Widget _preparation(List<String>? steps) {
    if (steps != null && steps.isNotEmpty) {
      return RecipeItemList('Préparation', steps, numbered: true);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Préparation'),
        if (steps == null)
          Row(
            children: [
              const SizedBox.square(
                dimension: AppSizes.smallIcon,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child:
                    Text('Chargement des étapes…', style: AppTextStyles.detail),
              ),
            ],
          )
        else
          Text('Les étapes ne sont pas disponibles pour cette recette.',
              style: AppTextStyles.detail),
      ],
    );
  }
}
