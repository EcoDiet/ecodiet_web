/// Modèle représentant une recette
class Recette {
  final String recetteId;
  final String titre;
  final String photo;
  final String etapes;
  final int dureeMinute;
  final int tempsBinId;

  Recette({
    required this.recetteId,
    required this.titre,
    required this.photo,
    this.etapes = '',
    required this.dureeMinute,
    required this.tempsBinId,
  });

  factory Recette.fromMap(Map<String, dynamic> map) {
    return Recette(
      recetteId: map['recette_id'] as String,
      titre: map['titre'] as String,
      photo: map['photo'] as String? ?? '',
      etapes: map['etapes'] as String? ?? '',
      dureeMinute: (map['duree_minute'] as num?)?.toInt() ?? 0,
      tempsBinId: (map['temps_bin_id'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'recette_id': recetteId,
      'titre': titre,
      'photo': photo,
      'etapes': etapes,
      'duree_minute': dureeMinute,
      'temps_bin_id': tempsBinId,
    };
  }
}

/// Modèle léger pour l'affichage des cartes (homepage, liste)
class RecettePreview {
  final String recetteId;
  final String titre;
  final String photo;
  final int dureeMinute;
  final int tempsBinId;
  final String? typePlatLibelle;
  final List<String> ingredients;
  final List<String> equipements;
  final List<String> allergenes;
  final List<String> occasions;
  final String? regimeLibelle;

  /// Compte qui a publié la recette : un membre, ou le compte officiel pour
  /// le catalogue d'origine (`null` si les données viennent du bridge).
  final String? auteurId;

  /// Publiée par le compte officiel « ecodiet » (catalogue d'origine).
  final bool auteurOfficiel;

  /// Date de publication (recettes des utilisateurs).
  final DateTime? creeLe;

  /// Pseudo de l'auteur, s'il a un profil public.
  final String? auteurPseudo;

  /// Photo de profil de l'auteur (chemin dans le bucket), ou `null`.
  final String? auteurPhoto;

  /// Moyenne des notes (1 à 5), ou `null` sans note.
  final double? noteMoyenne;
  final int nbNotes;

  /// Nombre de portions ; `null` pour le catalogue d'origine.
  final int? portions;

  RecettePreview({
    required this.recetteId,
    required this.titre,
    required this.photo,
    required this.dureeMinute,
    required this.tempsBinId,
    this.typePlatLibelle,
    this.ingredients = const [],
    this.equipements = const [],
    this.allergenes = const [],
    this.occasions = const [],
    this.regimeLibelle,
    this.auteurId,
    this.auteurOfficiel = false,
    this.creeLe,
    this.auteurPseudo,
    this.auteurPhoto,
    this.noteMoyenne,
    this.nbNotes = 0,
    this.portions,
  });

  /// Recette publiée par un membre (pas par le compte officiel).
  bool get isUserRecipe => auteurId != null && !auteurOfficiel;

  factory RecettePreview.fromMap(Map<String, dynamic> map) {
    final typePlat = _firstNestedString(
      map['fact_recette_type_plat'],
      'dim_type_plat',
      'libelle',
    );
    final regime = _firstNestedString(
      map['fact_recette_regime'],
      'dim_regime',
      'libelle',
    );

    return RecettePreview(
      recetteId: map['recette_id'] as String,
      titre: map['titre'] as String,
      photo: map['photo'] as String? ?? '',
      dureeMinute: (map['duree_minute'] as num?)?.toInt() ?? 0,
      tempsBinId: (map['temps_bin_id'] as num?)?.toInt() ?? 0,
      typePlatLibelle: typePlat,
      ingredients: _nestedStrings(
        map['fact_ingredients_recette'],
        'dim_ingredient',
        'nom_ingredient',
      ),
      equipements: _nestedStrings(
        map['fact_recette_equipement'],
        'dim_equipement',
        'nom_equipement',
      ),
      allergenes: _nestedStrings(
        map['fact_recette_allergene'],
        'dim_allergene',
        'libelle',
      ),
      occasions: _nestedStrings(
        map['fact_recette_occasion'],
        'dim_occasion',
        'libelle',
      ),
      regimeLibelle: regime,
    );
  }

  static String? _firstNestedString(
    dynamic value,
    String relationKey,
    String fieldKey,
  ) {
    final values = _nestedStrings(value, relationKey, fieldKey);
    return values.isEmpty ? null : values.first;
  }

  static List<String> _nestedStrings(
    dynamic value,
    String relationKey,
    String fieldKey,
  ) {
    if (value is! List) return const [];

    return value
        .map((row) {
          if (row is! Map) return null;
          final nested = row[relationKey];
          if (nested is Map) return nested[fieldKey]?.toString();
          if (nested is List && nested.isNotEmpty && nested.first is Map) {
            return (nested.first as Map)[fieldKey]?.toString();
          }
          return null;
        })
        .whereType<String>()
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
  }
}

/// Modèle représentant un allergène
class Allergene {
  final int allergeneId;
  final String libelle;

  Allergene({required this.allergeneId, required this.libelle});

  factory Allergene.fromMap(Map<String, dynamic> map) {
    return Allergene(
      allergeneId: map['allergene_id'] as int,
      libelle: map['libelle'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'allergene_id': allergeneId,
      'libelle': libelle,
    };
  }
}

/// Modèle représentant un équipement
class Equipement {
  final int equipementId;
  final String nomEquipement;

  Equipement({required this.equipementId, required this.nomEquipement});

  factory Equipement.fromMap(Map<String, dynamic> map) {
    return Equipement(
      equipementId: map['equipement_id'] as int,
      nomEquipement: map['nom_equipement'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'equipement_id': equipementId,
      'nom_equipement': nomEquipement,
    };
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

  Map<String, dynamic> toMap() {
    return {
      'ingredient_id': ingredientId,
      'nom_ingredient': nomIngredient,
    };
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

  Map<String, dynamic> toMap() {
    return {
      'occasion_id': occasionId,
      'libelle': libelle,
    };
  }
}

/// Modèle représentant un régime alimentaire
class Regime {
  final int regimeId;
  final String libelle;

  Regime({required this.regimeId, required this.libelle});

  factory Regime.fromMap(Map<String, dynamic> map) {
    return Regime(
      regimeId: map['regime_id'] as int,
      libelle: map['libelle'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'regime_id': regimeId,
      'libelle': libelle,
    };
  }
}

/// Modèle représentant un type de plat
class TypePlat {
  final int typePlatId;
  final String libelle;

  TypePlat({required this.typePlatId, required this.libelle});

  factory TypePlat.fromMap(Map<String, dynamic> map) {
    return TypePlat(
      typePlatId: map['type_plat_id'] as int,
      libelle: map['libelle'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type_plat_id': typePlatId,
      'libelle': libelle,
    };
  }
}

/// Modèle représentant un bin de temps (plage de durée)
class TempsBin {
  final int tempsBinId;
  final String libelle;
  final int minMinutes;
  final int maxMinutes;

  TempsBin({
    required this.tempsBinId,
    required this.libelle,
    required this.minMinutes,
    required this.maxMinutes,
  });

  factory TempsBin.fromMap(Map<String, dynamic> map) {
    return TempsBin(
      tempsBinId: map['temps_bin_id'] as int,
      libelle: map['libelle'] as String,
      minMinutes: map['min_minutes'] as int,
      maxMinutes: map['max_minutes'] as int,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'temps_bin_id': tempsBinId,
      'libelle': libelle,
      'min_minutes': minMinutes,
      'max_minutes': maxMinutes,
    };
  }
}

/// Modèle représentant une recette complète avec toutes ses relations
class RecetteComplete {
  final Recette recette;
  final TempsBin? tempsBin;
  final List<Allergene> allergenes;
  final List<Equipement> equipements;
  final List<Ingredient> ingredients;
  final List<Occasion> occasions;
  final Regime? regime;
  final TypePlat? typePlat;

  /// Compte qui a publié la recette : un membre, ou le compte officiel pour
  /// le catalogue d'origine.
  final String? auteurId;

  /// Publiée par le compte officiel « ecodiet » (catalogue d'origine).
  final bool auteurOfficiel;

  /// Pseudo et photo de l'auteur, s'il a un profil public.
  final String? auteurPseudo;
  final String? auteurPhoto;

  /// Nombre de portions ; `null` pour le catalogue d'origine.
  final int? portions;

  /// Moyenne des notes (1 à 5), ou `null` sans note.
  final double? noteMoyenne;
  final int nbNotes;
  final int nbCommentaires;

  RecetteComplete({
    required this.recette,
    this.tempsBin,
    this.allergenes = const [],
    this.equipements = const [],
    this.ingredients = const [],
    this.occasions = const [],
    this.regime,
    this.typePlat,
    this.auteurId,
    this.auteurOfficiel = false,
    this.auteurPseudo,
    this.auteurPhoto,
    this.portions,
    this.noteMoyenne,
    this.nbNotes = 0,
    this.nbCommentaires = 0,
  });
}
