import 'package:flutter/material.dart';

import 'recipe.dart';
import '../services/carbon_calculator.dart';
import '../services/nutrition_calculator.dart';
import '../services/ecodiet_api.dart';
import '../services/recipe_text.dart' show formatDuration;
import '../services/season_calendar.dart';
import '../utils/text_labels.dart';

/// Recette telle qu'affichée par les cartes. Qu'elle soit en favori se lit
/// dans [FavoritesService], la seule source.
class RecipeDisplayModel {
  final String id;
  final String title;
  final String category;

  /// Listes telles que la base les donne, une ligne par élément : une ligne
  /// peut contenir une virgule (« 2 oignons, émincés »).
  final List<String> ingredients;
  final List<String> utensils;
  final String diets;
  final List<String> allergens;
  final List<String> occasions;

  /// Durée en minutes, ou `null` si inconnue.
  final int? durationMinutes;

  /// Durée affichée, au même format que la fiche (« 45 min », « 4h 45min »).
  String get duration =>
      durationMinutes == null ? '' : formatDuration(durationMinutes!);
  final String? imageUrl;

  /// Saisonnalité au mois courant ; `null` sans produit frais significatif.
  final RecipeSeason? season;

  /// Impact carbone estimé ; `null` si trop d'ingrédients sont inconnus.
  final RecipeCarbon? carbon;

  /// Score santé estimé ; `null` si trop d'ingrédients sont inconnus.
  final RecipeNutrition? health;

  /// Pseudo de l'auteur, pour les recettes publiées par un membre.
  final String? authorPseudo;

  /// Moyenne des notes des membres, ou `null` sans note.
  final double? rating;
  final int ratingCount;

  /// Nombre de portions, pour les recettes des membres.
  final int? portions;

  /// Compte qui a publié la recette et date de publication.
  final String? authorId;
  final DateTime? createdAt;

  /// Recette du catalogue d'origine, publiée par le compte officiel.
  final bool authorOfficial;

  /// Publiée par un membre (pas par le compte officiel du catalogue).
  bool get byMember => authorId != null && !authorOfficial;

  /// Photo de profil de l'auteur (chemin dans le bucket), ou `null`.
  final String? authorPhoto;

  RecipeDisplayModel({
    required this.id,
    required this.title,
    required this.category,
    required this.ingredients,
    this.utensils = const [],
    this.diets = '',
    this.allergens = const [],
    this.occasions = const [],
    this.durationMinutes,
    this.imageUrl,
    this.season,
    this.carbon,
    this.health,
    this.authorPseudo,
    this.rating,
    this.ratingCount = 0,
    this.portions,
    this.authorId,
    this.authorOfficial = false,
    this.createdAt,
    this.authorPhoto,
  });

  /// Badge « De saison » : tous les produits frais sont de saison ce mois-ci.
  bool get inSeason => season?.inSeason ?? false;

  static RecipeDisplayModel fromPreview(RecipePreview recipe, {DateTime? now}) {
    final rawCategory = (recipe.dishTypeLabel ?? 'Recette').trim();
    final category = normalizeTypeLabel(rawCategory);
    final diets = (recipe.dietLabel ?? '').trim();

    return RecipeDisplayModel(
      id: recipe.recipeId,
      title: recipe.title,
      category: category,
      ingredients: recipe.ingredients,
      utensils: recipe.utensils,
      diets: diets,
      allergens: recipe.allergens,
      occasions: recipe.occasions,
      durationMinutes:
          recipe.durationMinutes > 0 ? recipe.durationMinutes : null,
      imageUrl: recipe.photo.isNotEmpty ? recipeImageUrl(recipe.photo) : null,
      season: SeasonCalendar.instance
          .evaluate(recipe.ingredients, (now ?? DateTime.now()).month),
      carbon: CarbonCalculator.instance.evaluate(recipe.ingredients),
      health: NutritionCalculator.instance.evaluate(recipe.ingredients),
      authorPseudo: recipe.authorPseudo,
      rating: recipe.noteMoyenne,
      ratingCount: recipe.nbNotes,
      portions: recipe.portions,
      authorId: recipe.authorId,
      authorOfficial: recipe.authorOfficial,
      createdAt: recipe.createdAt,
      authorPhoto: recipe.authorPhoto,
    );
  }
}

/// Quiz tel que la carte de l'accueil l'affiche (avec icône).
class QuizPreview {
  final String id;
  final String title;
  final String description;
  final String? imageUrl;
  final IconData icon;

  QuizPreview({
    required this.id,
    required this.title,
    required this.description,
    this.imageUrl,
    this.icon = Icons.quiz_outlined,
  });
}

enum RecipeSortMode {
  pertinence,
  titleAsc,
  titleDesc,
  durationAsc,
  durationDesc,

  /// Du moins au plus polluant ; les recettes sans estimation en dernier.
  carboneAsc,

  /// Meilleur score santé d'abord ; sans estimation en dernier.
  santeAsc,

  /// Meilleure moyenne d'abord, à égalité la plus notée ; sans note en dernier.
  noteDesc,

  /// Plus adaptées à l'objectif de la personne connectée d'abord.
  objectif,

  /// Recettes des membres, de la plus récente à la plus ancienne ; le
  /// catalogue d'origine ensuite.
  recentDesc,
}

extension RecipeSortModeLabel on RecipeSortMode {
  /// Libellé du menu « Trier par ».
  String get label => switch (this) {
        RecipeSortMode.pertinence => 'Pertinence',
        RecipeSortMode.titleAsc => 'De A à Z',
        RecipeSortMode.titleDesc => 'De Z à A',
        RecipeSortMode.durationAsc => 'Plus rapides',
        RecipeSortMode.durationDesc => 'Plus longues',
        RecipeSortMode.carboneAsc => 'Plus faible impact carbone',
        RecipeSortMode.santeAsc => 'Meilleur score santé',
        RecipeSortMode.noteDesc => 'Mieux notées',
        RecipeSortMode.objectif => 'Adaptées à mon objectif',
        RecipeSortMode.recentDesc => 'Plus récentes',
      };

  /// Libellé court, sur le bouton de tri et la pastille du tri en cours.
  String get shortLabel => switch (this) {
        RecipeSortMode.pertinence => 'Pertinence',
        RecipeSortMode.titleAsc => 'A → Z',
        RecipeSortMode.titleDesc => 'Z → A',
        RecipeSortMode.durationAsc => 'Plus rapides',
        RecipeSortMode.durationDesc => 'Plus longues',
        RecipeSortMode.carboneAsc => 'Carbone',
        RecipeSortMode.santeAsc => 'Santé',
        RecipeSortMode.noteDesc => 'Mieux notées',
        RecipeSortMode.objectif => 'Mon objectif',
        RecipeSortMode.recentDesc => 'Récentes',
      };

  IconData get icon => switch (this) {
        RecipeSortMode.pertinence => Icons.auto_awesome_outlined,
        RecipeSortMode.titleAsc ||
        RecipeSortMode.titleDesc =>
          Icons.sort_by_alpha_rounded,
        RecipeSortMode.durationAsc ||
        RecipeSortMode.durationDesc =>
          Icons.schedule_rounded,
        RecipeSortMode.carboneAsc => Icons.eco_outlined,
        RecipeSortMode.santeAsc => Icons.favorite_border_rounded,
        RecipeSortMode.noteDesc => Icons.star_border_rounded,
        RecipeSortMode.objectif => Icons.flag_outlined,
        RecipeSortMode.recentDesc => Icons.calendar_today_outlined,
      };
}

/// Choix du menu « Trier par », dans l'ordre affiché. « De Z à A » et
/// « Plus longues » servent peu : ils n'y figurent plus.
const sortMenuModes = [
  RecipeSortMode.pertinence,
  RecipeSortMode.durationAsc,
  RecipeSortMode.carboneAsc,
  RecipeSortMode.santeAsc,
  RecipeSortMode.noteDesc,
  RecipeSortMode.objectif,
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
