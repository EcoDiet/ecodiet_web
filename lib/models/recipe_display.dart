import 'recipe.dart';
import '../services/carbon_calculator.dart';
import '../services/nutrition_calculator.dart';
import '../services/recipe_text.dart' show formatDuration;
import '../services/season_calendar.dart';
import '../utils/recipe_image.dart';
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
      rating: recipe.rating,
      ratingCount: recipe.ratingCount,
      portions: recipe.portions,
      authorId: recipe.authorId,
      authorOfficial: recipe.authorOfficial,
      createdAt: recipe.createdAt,
      authorPhoto: recipe.authorPhoto,
    );
  }
}
