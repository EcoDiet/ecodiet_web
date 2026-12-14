import 'package:flutter/material.dart';

import '../../rules/draft_ingredients.dart';
import '../../rules/nutrition_calculator.dart';
import '../../rules/season_calendar.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_card.dart';
import '../../widgets/recipe/carbon_badge.dart';
import '../../widgets/recipe/health_badge.dart';

const _months = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', //
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
];

/// « Scores en direct » : carbone, santé et saison de la recette en cours de
/// saisie.
class LiveScoresCard extends StatelessWidget {
  const LiveScoresCard({
    super.key,
    required this.scores,
    required this.hasIngredients,
    required this.portions,
    required this.month,
    this.embedded = false,
  });

  final DraftScores scores;

  /// Faux : invite à ajouter des ingrédients.
  final bool hasIngredients;

  /// `null` si le nombre n'est pas valable : pas de calories par portion.
  final int? portions;

  /// Mois de la note de saison, de 1 à 12.
  final int month;

  /// Dans le formulaire (téléphone), sur fond sable plutôt qu'en carte.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final health = scores.health;
    final season = scores.season;
    final lines = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.s,
      children: [
        Text('Scores en direct', style: AppTextStyles.label),
        _carbonLine(),
        if (health != null) _healthLine(health),
        if (season != null) _seasonLine(season),
      ],
    );
    if (!embedded) return AppCard(child: lines);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.m),
      decoration: const BoxDecoration(
          color: AppColors.sand, borderRadius: AppRadius.field),
      child: lines,
    );
  }

  Widget _carbonLine() {
    if (!hasIngredients) {
      return Text('Ajoute des ingrédients pour voir les scores.',
          style: AppTextStyles.detail);
    }
    final carbon = scores.carbon;
    if (carbon == null) {
      return Text(
        'Pas encore de score carbone : ${scores.recognized} ingrédient(s) '
        'reconnu(s) sur ${scores.counted}. Il en faut au moins les trois quarts.',
        style: AppTextStyles.body,
      );
    }
    return Row(children: [
      CarbonBadge(carbon: carbon),
      const SizedBox(width: AppSpacing.s),
      Expanded(
        child: Text(
          'Impact ${carbon.grade.label.toLowerCase()} : ${carbon.intensityLabel}',
          style: AppTextStyles.body,
        ),
      ),
    ]);
  }

  /// « Note santé bonne : 180 kcal pour 100 g, 450 kcal par portion. »
  Widget _healthLine(RecipeNutrition health) {
    final per100g = health.per100g.kcal.round();
    final perPortion =
        portions != null ? health.perPortion(portions!).kcal.round() : null;
    return Row(children: [
      HealthBadge(nutrition: health),
      const SizedBox(width: AppSpacing.s),
      Expanded(
        child: Text(
          'Note santé ${health.grade.label.toLowerCase()} : $per100g kcal pour 100 g'
          '${perPortion != null ? ', $perPortion kcal par portion' : ''}.',
          style: AppTextStyles.body,
        ),
      ),
    ]);
  }

  Widget _seasonLine(RecipeSeason season) {
    final monthName = _months[month - 1];
    final text = season.inSeason
        ? 'De saison en $monthName.'
        : season.score == 0
            ? 'Hors saison en $monthName'
                '${season.hasImported ? ', avec un produit importé' : ''}.'
            : '${(season.score * 100).round()} % des produits frais sont de saison '
                'en $monthName'
                '${season.hasImported ? ', et la recette contient un produit importé' : ''}.';
    return Row(children: [
      Icon(Icons.eco_outlined,
          size: AppSizes.smallIcon,
          color: season.inSeason ? AppColors.green : AppColors.muted),
      const SizedBox(width: AppSpacing.s),
      Expanded(child: Text(text, style: AppTextStyles.body)),
    ]);
  }
}
