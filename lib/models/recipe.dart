/// Modèle représentant une recette
class Recipe {
  final String recipeId;
  final String title;
  final String photo;
  final String steps;
  final int durationMinutes;
  final int timeBinId;

  Recipe({
    required this.recipeId,
    required this.title,
    required this.photo,
    this.steps = '',
    required this.durationMinutes,
    required this.timeBinId,
  });

  factory Recipe.fromMap(Map<String, dynamic> map) {
    return Recipe(
      recipeId: map['recette_id'] as String,
      title: map['titre'] as String,
      photo: map['photo'] as String? ?? '',
      steps: map['etapes'] as String? ?? '',
      durationMinutes: (map['duree_minute'] as num?)?.toInt() ?? 0,
      timeBinId: (map['temps_bin_id'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Modèle léger pour l'affichage des cartes (homepage, liste)
class RecipePreview {
  final String recipeId;
  final String title;
  final String photo;
  final int durationMinutes;
  final int timeBinId;
  final String? dishTypeLabel;
  final List<String> ingredients;
  final List<String> utensils;
  final List<String> allergens;
  final List<String> occasions;
  final String? dietLabel;

  /// Compte qui a publié la recette : un membre, ou le compte officiel pour
  /// le catalogue d'origine (`null` si la vue ne le donne pas).
  final String? authorId;

  /// Publiée par le compte officiel « ecodiet » (catalogue d'origine).
  final bool authorOfficial;

  /// Date de publication (recettes des utilisateurs).
  final DateTime? createdAt;

  /// Pseudo de l'auteur, s'il a un profil public.
  final String? authorPseudo;

  /// Photo de profil de l'auteur (chemin dans le bucket), ou `null`.
  final String? authorPhoto;

  /// Moyenne des notes (1 à 5), ou `null` sans note.
  final double? noteMoyenne;
  final int nbNotes;

  /// Nombre de portions ; `null` pour le catalogue d'origine.
  final int? portions;

  RecipePreview({
    required this.recipeId,
    required this.title,
    required this.photo,
    required this.durationMinutes,
    required this.timeBinId,
    this.dishTypeLabel,
    this.ingredients = const [],
    this.utensils = const [],
    this.allergens = const [],
    this.occasions = const [],
    this.dietLabel,
    this.authorId,
    this.authorOfficial = false,
    this.createdAt,
    this.authorPseudo,
    this.authorPhoto,
    this.noteMoyenne,
    this.nbNotes = 0,
    this.portions,
  });

  /// Recette publiée par un membre (pas par le compte officiel).
  bool get isUserRecipe => authorId != null && !authorOfficial;
}

/// Modèle représentant un allergène
class Allergen {
  final int allergenId;
  final String libelle;

  Allergen({required this.allergenId, required this.libelle});

  factory Allergen.fromMap(Map<String, dynamic> map) {
    return Allergen(
      allergenId: map['allergene_id'] as int,
      libelle: map['libelle'] as String,
    );
  }
}

/// Modèle représentant un équipement
class Utensil {
  final int utensilId;
  final String name;

  Utensil({required this.utensilId, required this.name});

  factory Utensil.fromMap(Map<String, dynamic> map) {
    return Utensil(
      utensilId: map['equipement_id'] as int,
      name: map['nom_equipement'] as String,
    );
  }
}

/// Modèle représentant un ingrédient
class Ingredient {
  final int ingredientId;
  final String nomIngredient;

  Ingredient({required this.ingredientId, required this.nomIngredient});

  factory Ingredient.fromMap(Map<String, dynamic> map) {
    return Ingredient(
      ingredientId: map['ingredient_id'] as int,
      nomIngredient: map['nom_ingredient'] as String,
    );
  }
}

/// Modèle représentant une occasion
class Occasion {
  final int occasionId;
  final String libelle;

  Occasion({required this.occasionId, required this.libelle});

  factory Occasion.fromMap(Map<String, dynamic> map) {
    return Occasion(
      occasionId: map['occasion_id'] as int,
      libelle: map['libelle'] as String,
    );
  }
}

/// Modèle représentant un régime alimentaire
class Diet {
  final int dietId;
  final String libelle;

  Diet({required this.dietId, required this.libelle});

  factory Diet.fromMap(Map<String, dynamic> map) {
    return Diet(
      dietId: map['regime_id'] as int,
      libelle: map['libelle'] as String,
    );
  }
}

/// Modèle représentant un type de plat
class DishType {
  final int dishTypeId;
  final String libelle;

  DishType({required this.dishTypeId, required this.libelle});

  factory DishType.fromMap(Map<String, dynamic> map) {
    return DishType(
      dishTypeId: map['type_plat_id'] as int,
      libelle: map['libelle'] as String,
    );
  }
}

/// Modèle représentant un bin de temps (plage de durée)
class TimeBin {
  final int timeBinId;
  final String libelle;
  final int minMinutes;
  final int maxMinutes;

  TimeBin({
    required this.timeBinId,
    required this.libelle,
    required this.minMinutes,
    required this.maxMinutes,
  });

  factory TimeBin.fromMap(Map<String, dynamic> map) {
    return TimeBin(
      timeBinId: map['temps_bin_id'] as int,
      libelle: map['libelle'] as String,
      minMinutes: map['min_minutes'] as int,
      maxMinutes: map['max_minutes'] as int,
    );
  }
}

/// Modèle représentant une recette complète avec toutes ses relations
class RecipeDetails {
  final Recipe recipe;
  final TimeBin? timeBin;
  final List<Allergen> allergens;
  final List<Utensil> utensils;
  final List<Ingredient> ingredients;
  final List<Occasion> occasions;
  final Diet? diet;
  final DishType? dishType;

  /// Compte qui a publié la recette : un membre, ou le compte officiel pour
  /// le catalogue d'origine.
  final String? authorId;

  /// Publiée par le compte officiel « ecodiet » (catalogue d'origine).
  final bool authorOfficial;

  /// Pseudo et photo de l'auteur, s'il a un profil public.
  final String? authorPseudo;
  final String? authorPhoto;

  /// Nombre de portions ; `null` pour le catalogue d'origine.
  final int? portions;

  /// Moyenne des notes (1 à 5), ou `null` sans note.
  final double? noteMoyenne;
  final int nbNotes;
  final int nbCommentaires;

  RecipeDetails({
    required this.recipe,
    this.timeBin,
    this.allergens = const [],
    this.utensils = const [],
    this.ingredients = const [],
    this.occasions = const [],
    this.diet,
    this.dishType,
    this.authorId,
    this.authorOfficial = false,
    this.authorPseudo,
    this.authorPhoto,
    this.portions,
    this.noteMoyenne,
    this.nbNotes = 0,
    this.nbCommentaires = 0,
  });
}
