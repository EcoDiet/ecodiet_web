import 'package:flutter/material.dart';

import '../services/carbon_calculator.dart';
import '../services/nutrition_calculator.dart';

enum RecipeSortMode {
  relevance,
  titleAsc,
  titleDesc,
  durationAsc,
  durationDesc,

  /// Du moins au plus polluant ; les recettes sans estimation en dernier.
  carbonAsc,

  /// Meilleur score santé d'abord ; sans estimation en dernier.
  healthAsc,

  /// Meilleure moyenne d'abord, à égalité la plus notée ; sans note en dernier.
  ratingDesc,

  /// Plus adaptées à l'objectif de la personne connectée d'abord.
  goal,

  /// Recettes des membres, de la plus récente à la plus ancienne ; le
  /// catalogue d'origine ensuite.
  recentDesc,
}

extension RecipeSortModeLabel on RecipeSortMode {
  /// Libellé du menu « Trier par ».
  String get label => switch (this) {
        RecipeSortMode.relevance => 'Pertinence',
        RecipeSortMode.titleAsc => 'De A à Z',
        RecipeSortMode.titleDesc => 'De Z à A',
        RecipeSortMode.durationAsc => 'Plus rapides',
        RecipeSortMode.durationDesc => 'Plus longues',
        RecipeSortMode.carbonAsc => 'Plus faible impact carbone',
        RecipeSortMode.healthAsc => 'Meilleur score santé',
        RecipeSortMode.ratingDesc => 'Mieux notées',
        RecipeSortMode.goal => 'Adaptées à mon objectif',
        RecipeSortMode.recentDesc => 'Plus récentes',
      };

  /// Libellé court, sur le bouton de tri et la pastille du tri en cours.
  String get shortLabel => switch (this) {
        RecipeSortMode.relevance => 'Pertinence',
        RecipeSortMode.titleAsc => 'A → Z',
        RecipeSortMode.titleDesc => 'Z → A',
        RecipeSortMode.durationAsc => 'Plus rapides',
        RecipeSortMode.durationDesc => 'Plus longues',
        RecipeSortMode.carbonAsc => 'Carbone',
        RecipeSortMode.healthAsc => 'Santé',
        RecipeSortMode.ratingDesc => 'Mieux notées',
        RecipeSortMode.goal => 'Mon objectif',
        RecipeSortMode.recentDesc => 'Récentes',
      };

  IconData get icon => switch (this) {
        RecipeSortMode.relevance => Icons.auto_awesome_outlined,
        RecipeSortMode.titleAsc ||
        RecipeSortMode.titleDesc =>
          Icons.sort_by_alpha_rounded,
        RecipeSortMode.durationAsc ||
        RecipeSortMode.durationDesc =>
          Icons.schedule_rounded,
        RecipeSortMode.carbonAsc => Icons.eco_outlined,
        RecipeSortMode.healthAsc => Icons.favorite_border_rounded,
        RecipeSortMode.ratingDesc => Icons.star_border_rounded,
        RecipeSortMode.goal => Icons.flag_outlined,
        RecipeSortMode.recentDesc => Icons.calendar_today_outlined,
      };
}

/// Choix du menu « Trier par », dans l'ordre affiché. « De Z à A » et
/// « Plus longues » servent peu : ils n'y figurent plus.
const sortMenuModes = [
  RecipeSortMode.relevance,
  RecipeSortMode.durationAsc,
  RecipeSortMode.carbonAsc,
  RecipeSortMode.healthAsc,
  RecipeSortMode.ratingDesc,
  RecipeSortMode.goal,
  RecipeSortMode.recentDesc,
  RecipeSortMode.titleAsc,
];

class RecipeFilters {
  Set<String> ingredients;
  Set<String> utensils;
  Set<String> diets;
  Set<String> allergens;
  int? minTimeMinutes;
  int? maxTimeMinutes;

  /// Seulement les recettes au badge « De saison ».
  bool inSeasonOnly;

  /// Note carbone et score santé au plus égaux à ces lettres (A est la
  /// meilleure) ; les recettes sans estimation sont écartées.
  CarbonGrade? maxCarbonGrade;
  HealthGrade? maxHealthGrade;

  /// Moyenne des membres au moins égale ; les recettes sans note sont écartées.
  double? minRating;

  /// Seulement les recettes « très adaptées » à son objectif.
  bool goalFitOnly;

  /// Seulement les recettes publiées par des membres.
  bool membersOnly;

  RecipeFilters({
    required this.ingredients,
    required this.utensils,
    required this.diets,
    required this.allergens,
    this.minTimeMinutes,
    this.maxTimeMinutes,
    this.inSeasonOnly = false,
    this.maxCarbonGrade,
    this.maxHealthGrade,
    this.minRating,
    this.goalFitOnly = false,
    this.membersOnly = false,
  });

  factory RecipeFilters.empty() {
    return RecipeFilters(
      ingredients: <String>{},
      utensils: <String>{},
      diets: <String>{},
      allergens: <String>{},
    );
  }

  RecipeFilters copy() {
    return RecipeFilters(
      ingredients: {...ingredients},
      utensils: {...utensils},
      diets: {...diets},
      allergens: {...allergens},
      minTimeMinutes: minTimeMinutes,
      maxTimeMinutes: maxTimeMinutes,
      inSeasonOnly: inSeasonOnly,
      maxCarbonGrade: maxCarbonGrade,
      maxHealthGrade: maxHealthGrade,
      minRating: minRating,
      goalFitOnly: goalFitOnly,
      membersOnly: membersOnly,
    );
  }

  bool get hasAny => activeCount > 0;

  int get activeCount {
    var count = 0;
    count += ingredients.length;
    count += utensils.length;
    count += diets.length;
    count += allergens.length;
    if (minTimeMinutes != null || maxTimeMinutes != null) count++;
    if (inSeasonOnly) count++;
    if (maxCarbonGrade != null) count++;
    if (maxHealthGrade != null) count++;
    if (minRating != null) count++;
    if (goalFitOnly) count++;
    if (membersOnly) count++;
    return count;
  }

  void reset() {
    ingredients.clear();
    utensils.clear();
    diets.clear();
    allergens.clear();
    minTimeMinutes = null;
    maxTimeMinutes = null;
    inSeasonOnly = false;
    maxCarbonGrade = null;
    maxHealthGrade = null;
    minRating = null;
    goalFitOnly = false;
    membersOnly = false;
  }
}
