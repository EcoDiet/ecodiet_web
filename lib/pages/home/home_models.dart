import 'package:flutter/material.dart';

import '../../models/recette.dart';
import '../../services/carbon_calculator.dart';
import '../../services/nutrition_calculator.dart';
import '../../services/ecodiet_api.dart';
import '../../services/season_calendar.dart';
import '../../utils/text_labels.dart';

/// Modèle local pour une recette avec favoris
class RecipeDisplayModel {
  final String id;
  final String title;
  final String category;
  final String ingredients;
  final String utensils;
  final String diets;
  final String allergens;
  final String occasions;
  final String duration;
  final double? budgetEur;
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
  bool isFavorite;

  RecipeDisplayModel({
    required this.id,
    required this.title,
    required this.category,
    required this.ingredients,
    this.utensils = '',
    this.diets = '',
    this.allergens = '',
    this.occasions = '',
    required this.duration,
    this.budgetEur,
    this.imageUrl,
    this.season,
    this.carbon,
    this.health,
    this.authorPseudo,
    this.rating,
    this.ratingCount = 0,
    this.portions,
    this.isFavorite = false,
  });

  /// Badge « De saison » : tous les produits frais sont de saison ce mois-ci.
  bool get inSeason => season?.inSeason ?? false;

  static RecipeDisplayModel fromPreview(
      RecettePreview recette, Set<String> favoriteIds,
      {DateTime? now}) {
    final rawCategory = (recette.typePlatLibelle ?? 'Recette').trim();
    final category = normalizeTypeLabel(rawCategory);
    final diets = (recette.regimeLibelle ?? '').trim();

    return RecipeDisplayModel(
      id: recette.recetteId,
      title: recette.titre,
      category: category,
      ingredients: recette.ingredients.join(', '),
      utensils: recette.equipements.join(', '),
      diets: diets,
      allergens: recette.allergenes.join(', '),
      occasions: recette.occasions.join(', '),
      duration: recette.dureeMinute > 0 ? "${recette.dureeMinute} min" : '',
      budgetEur: null,
      imageUrl:
          recette.photo.isNotEmpty ? recetteImageUrl(recette.photo) : null,
      season: SeasonCalendar.instance
          .evaluate(recette.ingredients, (now ?? DateTime.now()).month),
      carbon: CarbonCalculator.instance.evaluate(recette.ingredients),
      health: NutritionCalculator.instance.evaluate(recette.ingredients),
      authorPseudo: recette.auteurPseudo,
      rating: recette.noteMoyenne,
      ratingCount: recette.nbNotes,
      portions: recette.portions,
      isFavorite: favoriteIds.contains(recette.recetteId),
    );
  }
}

// Alias pour compatibilité avec AllRecipesPage
typedef Recipe = RecipeDisplayModel;

/// Modèle pour un quiz (local, avec icône)
class Quiz {
  final String id;
  final String title;
  final String description;
  final String? imageUrl;
  final IconData icon;

  Quiz({
    required this.id,
    required this.title,
    required this.description,
    this.imageUrl,
    this.icon = Icons.quiz_outlined,
  });
}

enum RecipeSortMode {
  pertinence,
  titreAsc,
  titreDesc,
  tempsAsc,
  tempsDesc,

  /// Du moins au plus polluant ; les recettes sans estimation en dernier.
  carboneAsc,
}

extension RecipeSortModeLabel on RecipeSortMode {
  String get label {
    switch (this) {
      case RecipeSortMode.pertinence:
        return 'Pertinence';
      case RecipeSortMode.titreAsc:
        return 'Titre A-Z';
      case RecipeSortMode.titreDesc:
        return 'Titre Z-A';
      case RecipeSortMode.tempsAsc:
        return 'Temps croissant';
      case RecipeSortMode.tempsDesc:
        return 'Temps décroissant';
      case RecipeSortMode.carboneAsc:
        return 'Impact carbone croissant';
    }
  }
}

class RecipeFilters {
  Set<String> ingredients;
  Set<String> utensils;
  Set<String> diets;
  Set<String> allergens;
  int? minTimeMinutes;
  int? maxTimeMinutes;

  /// Seulement les recettes au badge « De saison ».
  bool inSeasonOnly;

  RecipeFilters({
    required this.ingredients,
    required this.utensils,
    required this.diets,
    required this.allergens,
    this.minTimeMinutes,
    this.maxTimeMinutes,
    this.inSeasonOnly = false,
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
  }
}
