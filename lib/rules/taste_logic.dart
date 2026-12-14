import 'dart:math';

import '../models/recipe_display.dart';
import '../models/taste_profile.dart';
import '../utils/text_labels.dart';
import 'filter_labels.dart';
import 'ingredient_display.dart';
import 'recipe_filtering.dart';

// Les swipes (verdict, vote) sont des données stockées : ils vivent dans le
// modèle, réexportés ici pour les pages du swipe.
export '../models/taste_profile.dart'
    show SwipeVerdict, SwipeVerdictWeight, SwipeVote;
// Contraintes strictes : règle unique, rangée avec les filtres de l'accueil.
export 'recipe_filtering.dart'
    show
        DietConstraints,
        allergyKeywords,
        constraintsFromPreferences,
        isRecipeAllowed;

// Logique pure du swipe de goûts : choix des cartes, construction du profil
// et score des recettes. Sans état ni widget, donc testable unitairement.

/// Nombre de cartes proposées par session de swipe.
const int kSwipeDeckSize = 12;

// ── Caractéristiques d'une recette ──────────────────────────────────────────

/// Ingrédients trop courants pour dire quelque chose des goûts.
/// Comparé aux clés de `ingredientKey` (ASCII, singulier).
const Set<String> _staples = {
  'sel',
  'gros sel',
  'fleur de sel',
  'poivre',
  'sel et poivre',
  'sel poivre',
  'poivre du moulin',
  'eau',
  'huile',
  'huile d olive',
  'huile de tournesol',
  'huile vegetale',
  'sucre',
};

/// Tranche de durée : `rapide` (≤ 20 min), `moyen` (≤ 45 min) ou `long`.
String durationBucket(int minutes) {
  if (minutes <= 20) return 'rapide';
  if (minutes <= 45) return 'moyen';
  return 'long';
}

List<String> _tagKeys(Iterable<String> raw) => raw
    .map((e) => asciiFilterLabel(e).toLowerCase())
    .where((e) => e.isNotEmpty)
    .toSet()
    .toList();

/// Caractéristiques d'une recette et leur poids relatif. Les ingrédients se
/// partagent un poids total de 1,5 pour ne pas écraser le type de plat.
Map<String, double> tasteFeatures(RecipeDisplayModel recipe) {
  final features = <String, double>{};

  final type = normalizeTypeLabel(recipe.category);
  if (type.isNotEmpty && type != 'recette') {
    features['type:${normalizeAscii(type)}'] = 1.0;
  }

  features['regime:${recipeDietLevel(recipe).name}'] = 1.0;

  final minutes = recipe.durationMinutes;
  if (minutes != null && minutes > 0) {
    features['duree:${durationBucket(minutes)}'] = 0.6;
  }

  for (final occasion in _tagKeys(recipe.occasions)) {
    features['occ:$occasion'] = 0.5;
  }

  final ingredients = tasteIngredients(recipe).keys.toList();
  for (final ingredient in ingredients) {
    features['ing:$ingredient'] = 1.5 / ingredients.length;
  }

  return features;
}

/// Ingrédients marquants d'une recette (8 au plus, hors basiques), de la
/// clé vers le libellé lisible : `{'huile d olive': "Huile d'olive"}`.
Map<String, String> tasteIngredients(RecipeDisplayModel recipe) {
  final out = <String, String>{};
  for (final raw in recipe.ingredients) {
    final key = ingredientKey(raw);
    if (key.isEmpty || _staples.contains(key) || out.containsKey(key)) continue;
    out[key] = ingredientDisplayName(raw);
    if (out.length == 8) break;
  }
  return out;
}

// ── Choix des cartes ────────────────────────────────────────────────────────

/// Choisit `size` recettes compatibles avec le profil et aussi variées que
/// possible : à chaque tour, la recette qui apporte le plus de
/// caractéristiques encore jamais vues (type de plat, durée, régime…).
/// Les recettes avec photo passent en priorité.
List<RecipeDisplayModel> selectSwipeDeck(
  List<RecipeDisplayModel> source, {
  DietConstraints constraints = const DietConstraints(),
  int size = kSwipeDeckSize,
  Random? random,
}) {
  final allowed = source.where((r) => isRecipeAllowed(r, constraints)).toList()
    ..shuffle(random ?? Random());
  final withPhoto = allowed.where((r) => r.imageUrl != null).toList();
  final pool = withPhoto.length >= size ? withPhoto : allowed;

  final deck = <RecipeDisplayModel>[];
  final seen = <String>{};
  final seenTitles = <String>{};
  final remaining = [...pool];

  while (deck.length < size && remaining.isNotEmpty) {
    var bestIndex = -1;
    var bestGain = -1.0;
    for (var i = 0; i < remaining.length; i++) {
      final recipe = remaining[i];
      if (seenTitles.contains(recipe.title.toLowerCase())) continue;
      var gain = 0.0;
      for (final key in tasteFeatures(recipe).keys) {
        if (!seen.contains(key)) gain += key.startsWith('ing:') ? 0.3 : 1.0;
      }
      if (gain > bestGain) {
        bestGain = gain;
        bestIndex = i;
      }
    }
    if (bestIndex < 0) break;
    final picked = remaining.removeAt(bestIndex);
    deck.add(picked);
    seenTitles.add(picked.title.toLowerCase());
    seen.addAll(tasteFeatures(picked).keys);
  }
  return deck;
}

// ── Profil et score ─────────────────────────────────────────────────────────

/// Construit le profil à partir des votes. Les poids sont ramenés dans
/// [-1, 1] ; les « coups de cœur » sont gardés comme favoris à ajouter.
TasteProfile buildTasteProfile(
  List<RecipeDisplayModel> deck,
  List<SwipeVote> votes, {
  DateTime? now,
}) {
  final byId = {for (final r in deck) r.id: r};
  final raw = <String, double>{};
  final labels = <String, String>{};
  final superLikes = <String>{};

  for (final vote in votes) {
    final recipe = byId[vote.recipeId];
    if (recipe == null) continue;
    if (vote.verdict == SwipeVerdict.superLike) superLikes.add(recipe.id);
    tasteIngredients(recipe)
        .forEach((key, label) => labels['ing:$key'] = label);
    tasteFeatures(recipe).forEach((key, w) {
      raw[key] = (raw[key] ?? 0) + w * vote.verdict.weight;
    });
  }

  raw.removeWhere((_, v) => v.abs() < 1e-9);
  final maxAbs = raw.values.fold<double>(0, (m, v) => max(m, v.abs()));
  final weights = maxAbs == 0
      ? <String, double>{}
      : raw.map((k, v) => MapEntry(k, v / maxAbs));

  labels.removeWhere((key, _) => !weights.containsKey(key));

  final at = now ?? DateTime.now();
  return TasteProfile(
    weights: weights,
    labels: labels,
    // Données brutes horodatées : ce qui part en base.
    votes: votes.map((v) => v.stamped(at)).toList(),
    pendingFavoriteIds: superLikes,
    updatedAt: at,
  );
}

/// Affinité d'une recette avec le profil (0 si aucune caractéristique connue).
double tasteScore(RecipeDisplayModel recipe, TasteProfile profile) {
  var score = 0.0;
  tasteFeatures(recipe).forEach((key, w) {
    score += w * (profile.weights[key] ?? 0);
  });
  return score;
}

/// Trie par affinité décroissante ; à score égal, l'ordre d'origine est
/// conservé. Sans profil, la liste est rendue telle quelle.
List<RecipeDisplayModel> rankByTaste(
  List<RecipeDisplayModel> recipes,
  TasteProfile? profile,
) {
  if (profile == null || profile.isEmpty) return recipes;
  final indexed = [
    for (var i = 0; i < recipes.length; i++)
      (i: i, recipe: recipes[i], score: tasteScore(recipes[i], profile)),
  ];
  indexed.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    return byScore != 0 ? byScore : a.i.compareTo(b.i);
  });
  return indexed.map((e) => e.recipe).toList();
}

// ── Libellés ────────────────────────────────────────────────────────────────

const Map<String, String> _fixedLabels = {
  'regime:vegan': 'Végan',
  'regime:vegetarian': 'Végétarien',
  'regime:pescetarian': 'Poisson',
  'regime:carnivore': 'Viande',
  'duree:rapide': 'Vite prêt',
  'duree:moyen': 'Moins de 45 min',
  'duree:long': 'Plats mijotés',
  // Même idée que la durée « rapide » : un seul libellé, donc pas de doublon.
  'occ:rapide': 'Vite prêt',
};

/// Libellé lisible d'une caractéristique (`ing:lentilles` → « Lentilles »).
String tasteFeatureLabel(String key) {
  final fixed = _fixedLabels[key];
  if (fixed != null) return fixed;
  final colon = key.indexOf(':');
  final value = colon >= 0 ? key.substring(colon + 1) : key;
  // Les types sont en ASCII : `text_labels` leur rend leurs accents.
  if (key.startsWith('type:')) return typeDisplayLabel(value);
  return capitalizeFirst(value);
}

/// Les `count` goûts les plus marqués (poids positifs uniquement).
List<String> topTasteLabels(TasteProfile profile, {int count = 6}) {
  final positives = profile.weights.entries.where((e) => e.value > 0).toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final labels = <String>[];
  for (final entry in positives) {
    final label = profile.labels[entry.key] ?? tasteFeatureLabel(entry.key);
    if (!labels.contains(label)) labels.add(label);
    if (labels.length == count) break;
  }
  return labels;
}
