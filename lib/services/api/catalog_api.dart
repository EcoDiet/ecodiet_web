part of '../ecodiet_api.dart';

// Catalogue : recettes, fiches, recettes des membres et ingrédients.
mixin _CatalogApi on _ApiCore {
  /// Recettes publiées par [userId], de la plus récente à la plus ancienne.
  Future<List<RecettePreview>> getRecipesByAuthor(String userId) async {
    final all = await _catalogPreviews() ?? const <RecettePreview>[];
    return all.where((r) => r.auteurId == userId).toList()
      ..sort((a, b) =>
          (b.creeLe ?? DateTime(0)).compareTo(a.creeLe ?? DateTime(0)));
  }

  /// Fil : recettes des comptes que la personne connectée suit, de la plus
  /// récente à la plus ancienne. Vide si elle ne suit personne.
  Future<List<RecettePreview>> getFollowingFeed() async {
    final service = social;
    final me = supabaseUserId;
    if (service == null || me == null) return const [];
    final ids = await service.followingIds(me);
    if (ids.isEmpty) return const [];
    final all = await _catalogPreviews() ?? const <RecettePreview>[];
    return all.where((r) => ids.contains(r.auteurId)).toList()
      ..sort((a, b) =>
          (b.creeLe ?? DateTime(0)).compareTo(a.creeLe ?? DateTime(0)));
  }

  /// Dernières recettes des autres membres, pour trouver des comptes à suivre.
  /// Le catalogue du compte officiel n'en fait pas partie.
  Future<List<RecettePreview>> getRecentMemberRecipes({int limit = 12}) async {
    final me = supabaseUserId;
    final all = await _catalogPreviews() ?? const <RecettePreview>[];
    final members = all
        .where((r) => r.isUserRecipe && r.auteurId != me)
        .toList()
      ..sort((a, b) =>
          (b.creeLe ?? DateTime(0)).compareTo(a.creeLe ?? DateTime(0)));
    return members.take(limit).toList();
  }

  /// Oublie le catalogue en mémoire : la prochaine lecture le recharge, avec
  /// une recette tout juste publiée ou supprimée.
  void invalidateCatalogCache() {
    _catalogCache = null;
    _catalogCacheAt = null;
  }

  /// Recettes publiées par la personne connectée, de la plus récente à la
  /// plus ancienne.
  Future<List<RecettePreview>> getMyPublishedRecipes() async {
    final userId = supabaseUserId;
    if (userId == null) return const [];
    return getRecipesByAuthor(userId);
  }

  RecetteComplete _recetteCompleteFromRow(Map<String, dynamic> map) {
    final recette = Recette.fromMap(
      (map['recette'] ?? map) as Map<String, dynamic>,
    );

    TempsBin? tempsBin;
    if (map['temps_bin'] is Map<String, dynamic>) {
      tempsBin = TempsBin.fromMap(map['temps_bin'] as Map<String, dynamic>);
    }

    final allergenes = (map['allergenes'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => Allergene.fromMap(Map<String, dynamic>.from(m)))
        .toList();
    final equipements = (map['equipements'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => Equipement.fromMap(Map<String, dynamic>.from(m)))
        .toList();
    final ingredients = (map['ingredients'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => Ingredient.fromMap(Map<String, dynamic>.from(m)))
        .toList();
    final occasions = (map['occasions'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => Occasion.fromMap(Map<String, dynamic>.from(m)))
        .toList();

    Regime? regime;
    if (map['regime'] is Map<String, dynamic>) {
      regime = Regime.fromMap(map['regime'] as Map<String, dynamic>);
    }
    TypePlat? typePlat;
    if (map['type_plat'] is Map<String, dynamic>) {
      typePlat = TypePlat.fromMap(map['type_plat'] as Map<String, dynamic>);
    }

    String? text(String key) {
      final value = map[key]?.toString().trim() ?? '';
      return value.isEmpty ? null : value;
    }

    return RecetteComplete(
      recette: recette,
      tempsBin: tempsBin,
      allergenes: allergenes,
      equipements: equipements,
      ingredients: ingredients,
      occasions: occasions,
      regime: regime,
      typePlat: typePlat,
      auteurId: text('auteur_id'),
      auteurOfficiel: text('auteur_officiel') == 'true',
      auteurPseudo: text('auteur_pseudo'),
      auteurPhoto: text('auteur_photo'),
      portions: int.tryParse(text('portions') ?? ''),
      noteMoyenne: double.tryParse(text('note_moyenne') ?? ''),
      nbNotes: int.tryParse(text('nb_notes') ?? '') ?? 0,
      nbCommentaires: int.tryParse(text('nb_commentaires') ?? '') ?? 0,
    );
  }

  // ============================================================================
  // RECETTES
  // ============================================================================

  List<RecettePreview>? _catalogCache;
  DateTime? _catalogCacheAt;
  Future<List<RecettePreview>?>? _catalogPending;

  /// Vignettes du catalogue Supabase (vue v_recette_preview) : une requête
  /// au lieu des 13 tables brutes. `null` si indisponible.
  Future<List<RecettePreview>?> _catalogPreviews() async {
    if (!usesSupabaseCatalog) return null;
    if (_catalogCache != null && _isCacheValid(_catalogCacheAt)) {
      return _catalogCache;
    }
    // Appels simultanés (accueil : vignettes et filtres) : une seule requête.
    return _catalogPending ??=
        _fetchCatalog().whenComplete(() => _catalogPending = null);
  }

  Future<List<RecettePreview>?> _fetchCatalog() async {
    try {
      final rows = await _supabaseCatalog!.previewRows();
      if (rows == null || rows.isEmpty) return null;
      final previews = rows.map(_recettePreviewFromCatalogRow).toList();
      _catalogCache = previews;
      _catalogCacheAt = DateTime.now();
      return previews;
    } catch (error, stack) {
      _logIgnored('_catalogPreviews', error, stack);
      return null;
    }
  }

  /// Une vignette du catalogue Supabase.
  RecettePreview _recettePreviewFromCatalogRow(Map<String, dynamic> raw) {
    List<String> strings(dynamic v) =>
        v is List ? v.map((e) => '$e').where((e) => e.isNotEmpty).toList() : [];
    String? optional(dynamic v) {
      final s = v?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    return RecettePreview(
      recetteId: '${raw['recette_id'] ?? ''}',
      titre: '${raw['titre'] ?? ''}',
      photo: '${raw['photo'] ?? ''}',
      dureeMinute: _toInt(raw['duree_minute']),
      tempsBinId: _toInt(raw['temps_bin_id']),
      typePlatLibelle: optional(raw['type_plat']),
      regimeLibelle: optional(raw['regime']),
      ingredients: strings(raw['ingredients']),
      equipements: strings(raw['equipements']),
      allergenes: strings(raw['allergenes']),
      occasions: strings(raw['occasions']),
      auteurId: optional(raw['auteur_id']),
      auteurOfficiel: raw['auteur_officiel'] == true,
      creeLe: DateTime.tryParse('${raw['cree_le'] ?? ''}'),
      auteurPseudo: optional(raw['auteur_pseudo']),
      auteurPhoto: optional(raw['auteur_photo']),
      noteMoyenne: double.tryParse(optional(raw['note_moyenne']) ?? ''),
      nbNotes: _toInt(raw['nb_notes']),
      portions: int.tryParse(optional(raw['portions']) ?? ''),
    );
  }

  /// Fiche complète du catalogue Supabase (vue v_recette_complete) : une
  /// petite requête au lieu de 13 tables brutes. `null` si indisponible.
  Future<RecetteComplete?> _catalogRecette(String recetteId) async {
    if (!usesSupabaseCatalog) return null;
    try {
      final row = await _supabaseCatalog!.recetteRow(recetteId);
      return row == null ? null : _recetteCompleteFromRow(row);
    } catch (error, stack) {
      _logIgnored('_catalogRecette', error, stack);
      return null;
    }
  }

  /// Recettes (sans étapes) de [ids], dans l'ordre du catalogue (déjà en
  /// cache le plus souvent). Vide si le catalogue est indisponible.
  @override
  Future<List<Recette>> _recettesByIds(Set<String> ids) async {
    final catalog = await _catalogPreviews();
    if (catalog != null) {
      return [
        for (final p in catalog)
          if (ids.contains(p.recetteId))
            Recette(
              recetteId: p.recetteId,
              titre: p.titre,
              photo: p.photo,
              dureeMinute: p.dureeMinute,
              tempsBinId: p.tempsBinId,
            ),
      ];
    }
    return const [];
  }

  /// Tout le catalogue. Erreur si Supabase ne répond pas : les écrans
  /// affichent alors leur message d'indisponibilité.
  Future<List<RecettePreview>> getAllRecettesPreview() async {
    final catalog = await _catalogPreviews();
    if (catalog == null) {
      throw Exception('Catalogue indisponible pour le moment.');
    }
    return List.of(catalog);
  }

  Future<RecetteComplete?> getRecetteComplete(String recetteId) async {
    final cached = _recetteCompleteCache[recetteId];
    if (cached != null && _isCacheValid(_recetteCompleteCacheAt[recetteId])) {
      return cached;
    }
    final fromCatalog = await _catalogRecette(recetteId);
    if (fromCatalog != null) {
      _recetteCompleteCache[recetteId] = fromCatalog;
      _recetteCompleteCacheAt[recetteId] = DateTime.now();
    }
    return fromCatalog;
  }

  // ============================================================================
  // DONNÉES DE RÉFÉRENCE
  // ============================================================================

  Future<List<Ingredient>> getAllIngredients() async {
    // Avec le catalogue, les noms y sont déjà (même colonne nom_ingredient) :
    // inutile de télécharger dim_ingredients (~120 Ko) pour les filtres.
    final catalog = await _catalogPreviews();
    if (catalog == null) return [];
    final names = <String>{
      for (final r in catalog)
        ...r.ingredients.where((n) => n.trim().isNotEmpty)
    }.toList()
      ..sort();
    return [
      for (var i = 0; i < names.length; i++)
        Ingredient(ingredientId: i + 1, nomIngredient: names[i]),
    ];
  }
}
