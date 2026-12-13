import '../models/recipe_display.dart';
import '../models/recipe_filters.dart';
import '../models/user.dart' show UserPreferences;
import '../utils/text_labels.dart';
import 'goal_fit.dart';
import 'ingredient_text.dart' show removeAccents;
import 'recipe_text.dart' show fixMojibake, frenchRecipeText;

// Logique pure de recherche, filtrage, tri et recommandation des recettes
// de l'accueil : sans état ni widget, donc testable unitairement.

const List<String> fallbackIngredients = [
  'Poulet',
  'Tofu',
  'Tomate',
  'Courgette',
  'Œuf',
  'Riz',
  'Pâtes',
  'Fromage',
  'Poisson',
  'Lentilles',
];

const List<String> fallbackUtensils = [
  'Poêle',
  'Four',
  'Casserole',
  'Mixeur',
  'Cuiseur vapeur',
  'Wok',
  'Grill',
];

const List<String> fallbackDiets = [
  'Végétarien',
  'Végan',
  'Carnivore',
  'Pescétarien',
];

const List<String> fallbackAllergens = [
  'Gluten',
  'Lactose',
  'Arachides',
  'Fruits à coque',
  'Œufs',
  'Soja',
  'Poisson',
];

/// Libellé de filtre : sans accents, guillemets ni espaces superflus.
String asciiFilterLabel(String value) =>
    stripQuotesAndSpaces(normalizeAscii(value));

/// Sans accents, casse gardée. L'encodage est d'abord réparé par
/// [fixMojibake], la même règle qu'à l'affichage (« Ã© » → « é » → « e »).
String normalizeAscii(String input) => removeAccents(fixMojibake(input));

/// Libellé de filtre d'un ingrédient (« 2 c. à soupe d'huile dolive » →
/// « Huile d'olive ») : sans quantité ni accents, deux mots au plus. Les
/// apostrophes perdues par les données sont remises, et « d' » reste collé
/// au mot qu'il précède, pour que « dolive », « d olive » et « d'olive »
/// donnent le même libellé. Un libellé redonne le même libellé.
String ingredientFilterLabel(String raw) {
  final cleaned = frenchRecipeText(normalizeAscii(raw))
      .toLowerCase()
      .replaceAll('"', ' ')
      .replaceAll(RegExp(r'[0-9]+([.,][0-9]+)?'), ' ')
      .replaceAll(RegExp(r"[^a-z\s'-]"), ' ')
      .replaceAll(_elidedD, "d'")
      .replaceAll(_articleL, ' ')
      .replaceAll(_strayApostrophe, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  final canonicalIngredients = <String, String>{
    'poivre en grains': 'Poivre',
    'grains de poivre': 'Poivre',
    'grain poivre': 'Poivre',
    'grains poivre': 'Poivre',
    'poivre noir': 'Poivre',
    'poivre blanc': 'Poivre',
    'poivre': 'Poivre',
    'pommes de terre': 'Pomme de terre',
    'pomme de terre': 'Pomme de terre',
    'pois chiches': 'Pois chiches',
    'haricots verts': 'Haricots verts',
    'huile olive': "Huile d'olive",
    "huile d'olive": "Huile d'olive",
    'pates': 'Pates',
    'pâtes': 'Pates',
    'nouilles': 'Nouilles',
    'spaghetti': 'Pates',
    'tagliatelles': 'Pates',
    'riz': 'Riz',
    'farine': 'Farine',
    'pain': 'Pain',
    'poulet': 'Poulet',
    'dinde': 'Dinde',
    'canard': 'Canard',
    'boeuf': 'Boeuf',
    'bœuf': 'Boeuf',
    'veau': 'Veau',
    'porc': 'Porc',
    'agneau': 'Agneau',
    'jambon': 'Jambon',
    'lardons': 'Lardons',
    'saucisse': 'Saucisse',
    'saumon': 'Saumon',
    'thon': 'Thon',
    'cabillaud': 'Cabillaud',
    'poisson': 'Poisson',
    'crevettes': 'Crevettes',
    'crevette': 'Crevettes',
    'oeufs': 'Oeuf',
    'oeuf': 'Oeuf',
    'œufs': 'Oeuf',
    'œuf': 'Oeuf',
    'tomates': 'Tomate',
    'tomate': 'Tomate',
    'courgettes': 'Courgette',
    'courgette': 'Courgette',
    'carottes': 'Carotte',
    'carotte': 'Carotte',
    'oignons': 'Oignon',
    'oignon': 'Oignon',
    'ail': 'Ail',
    'champignons': 'Champignon',
    'champignon': 'Champignon',
    'lentilles': 'Lentilles',
    'poireaux': 'Poireau',
    'poireau': 'Poireau',
    'aubergines': 'Aubergine',
    'aubergine': 'Aubergine',
    'poivrons': 'Poivron',
    'poivron': 'Poivron',
    'fromage': 'Fromage',
    'mozzarella': 'Mozzarella',
    'parmesan': 'Parmesan',
    'gruyère': 'Gruyere',
    'gruyere': 'Gruyere',
    'lait': 'Lait',
    'crème': 'Creme',
    'creme': 'Creme',
    'beurre': 'Beurre',
    'citron': 'Citron',
    'curry': 'Curry',
  };

  for (final entry in canonicalIngredients.entries) {
    // Aussi après un « d' » (« 2 c. à soupe d'oignons »).
    final pattern = RegExp(
      "(^|\\s|\\bd')${RegExp.escape(entry.key)}(\\s|\$)",
      caseSensitive: false,
    );
    if (pattern.hasMatch(cleaned)) return entry.value;
  }

  final stopWords = {
    'a',
    'au',
    'aux',
    'd',
    'de',
    'des',
    'du',
    'en',
    'et',
    'la',
    'le',
    'les',
    'ou',
    'un',
    'une',
    'g',
    'kg',
    'l',
    'cl',
    'ml',
    'cm',
    'cuillère',
    'cuillères',
    'café',
    'soupe',
    'verre',
    'verres',
    'bol',
    'bols',
    'boîte',
    'boîtes',
    'bouteille',
    'bouteilles',
    'bouquet',
    'branche',
    'branches',
    'gousse',
    'gousses',
    'pincée',
    'pincées',
    'sachet',
    'tranche',
    'tranches',
    'morceau',
    'morceaux',
    'filet',
    'filets',
    'goutte',
    'gouttes',
    'trait',
    'traits',
    'quelques',
    'environ',
    "d'environ",
    'selon',
    // Le texte est déjà sans accents : les formes accentuées ne servaient à
    // rien, gardées pour mémoire.
    'goût',
    'gout',
    'facultatif',
    'option',
    'optionnel',
    'optionnelle',
    'frais',
    'fraîche',
    'fraiche',
    'haché',
    'hache',
    'hachée',
    'hachee',
    'émincé',
    'emince',
    'émincée',
    'emincee',
    'fermier',
    'fermière',
    'fermiere',
    'coupé',
    'coupe',
    'coupée',
    'coupee',
    'cuillere',
    'cuilleres',
    'cafe',
    'boite',
    'boites',
    'pincee',
    'pincees',
  };

  final words = cleaned
      .split(' ')
      .map((word) => word.trim())
      .where((word) => word.length > 1 && !stopWords.contains(word))
      // « d'huile d'olive » : le premier mot gardé perd son « d' ».
      .indexed
      .map((e) => e.$1 == 0 ? e.$2.replaceFirst("d'", '') : e.$2)
      .where((word) => word.isNotEmpty)
      .toList();

  if (words.isEmpty) return '';
  final label = words.take(2).join(' ');
  return label[0].toUpperCase() + label.substring(1);
}

/// « d olive » : l'élision tient au mot suivant.
final _elidedD = RegExp(r"\bd'?\s+(?=[aeiouyh])");

/// « l'huile » : l'article n'entre pas dans le libellé.
final _articleL = RegExp(r"\bl'");

/// Apostrophe qui ne suit pas un « d » élidé (« c'est »).
final _strayApostrophe = RegExp(r"(?<!\bd)'");

/// Libellés entiers que les noms des recettes ne permettent pas de corriger.
const Map<String, String> _labelFixes = {'Oeuf': 'Œuf'};

/// Remet les accents de libellés de filtre écrits sans (« Amandes emondees »
/// → « Amandes émondées »), mot à mot, d'après les noms accentués de
/// [names] : la graphie la plus fréquente l'emporte. « d olive » redevient
/// « d'olive ». Le filtrage compare des formes sans accents ni apostrophes :
/// il donne le même résultat avec l'un ou l'autre libellé.
List<String> withAccents(Iterable<String> labels, Iterable<String> names) {
  final spellings = <String, Map<String, int>>{};
  final word = RegExp(r'[a-zà-öø-ÿœæ]+');
  for (final name in names) {
    for (final match in word.allMatches(name.toLowerCase())) {
      final spelled = match[0]!;
      final ascii = normalizeAscii(spelled);
      if (ascii == spelled) continue;
      final counts = spellings.putIfAbsent(ascii, () => {});
      counts[spelled] = (counts[spelled] ?? 0) + 1;
    }
  }
  String restore(String w) {
    if (normalizeAscii(w) != w) return w;
    final counts = spellings[w.toLowerCase()];
    if (counts == null) return w;
    final best = counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    final upper = w[0] != w[0].toLowerCase();
    return upper ? best[0].toUpperCase() + best.substring(1) : best;
  }

  return {
    for (final label in labels)
      _labelFixes[label] ??
          label
              .replaceAllMapped(
                  RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿŒœÆæ]+'), (m) => restore(m[0]!))
              .replaceAllMapped(
                  RegExp(r"\b([dl]) (?=[aeiouyhéèêâîôû])",
                      caseSensitive: false),
                  (m) => "${m[1]}'"),
  }.toList()
    ..sort((a, b) => normalizeAscii(a.toLowerCase())
        .compareTo(normalizeAscii(b.toLowerCase())));
}

/// Textes normalisés d'une recette, calculés une fois (les champs de
/// [RecipeDisplayModel] sont immuables) au lieu d'à chaque frappe ou filtre.
class _RecipeIndex {
  _RecipeIndex(RecipeDisplayModel r)
      : searchFields = [
          r.title,
          r.category,
          r.ingredients.join(', '),
          r.utensils.join(', '),
          r.diets,
          r.allergens.join(', '),
          r.occasions.join(', '),
          // Sans accents : « epinard » trouve « Épinards crémeux ».
        ].map((v) => normalizeAscii(v.toLowerCase())).toList(growable: false),
        ingredientTags = r.ingredients
            .map(ingredientFilterLabel)
            .where((v) => v.isNotEmpty)
            .map((v) => v.toLowerCase())
            .toSet(),
        utensilText = normalizeAscii(r.utensils.join(', ')).toLowerCase(),
        dietText = normalizeAscii('${r.category} ${r.diets}').toLowerCase(),
        allergyText = _allergyText(r),
        durationMinutes = r.durationMinutes;

  final List<String> searchFields;
  final Set<String> ingredientTags;
  final String utensilText;
  final String dietText;
  final String allergyText;
  final int? durationMinutes;
}

final _recipeIndex = Expando<_RecipeIndex>('recipeIndex');

_RecipeIndex _indexOf(RecipeDisplayModel recipe) =>
    _recipeIndex[recipe] ??= _RecipeIndex(recipe);

/// Recherche sans tenir compte des majuscules ni des accents.
bool matchesSearch(RecipeDisplayModel recipe, String query) {
  if (query.isEmpty) return true;
  final q = normalizeAscii(query.toLowerCase());
  return _indexOf(recipe).searchFields.any((field) => field.contains(q));
}

/// Verdict de [recipe] pour [goal], ou `null`.
GoalFit? recipeGoalFit(RecipeDisplayModel recipe, UserGoal? goal) =>
    goal == null
        ? null
        : evaluateGoalFit(goal,
            nutrition: recipe.health,
            portions: recipe.portions,
            carbon: recipe.carbon,
            inSeason: recipe.inSeason);

/// [goal] : objectif de la personne connectée, pour [RecipeFilters.goalFitOnly]
/// (filtre ignoré sans objectif).
bool matchesFilters(RecipeDisplayModel recipe, RecipeFilters filters,
    {UserGoal? goal}) {
  final index = _indexOf(recipe);
  final ingredientTags = index.ingredientTags;
  final utensilText = index.utensilText;
  final dietText = index.dietText;

  if (filters.ingredients.isNotEmpty &&
      !filters.ingredients.any((v) =>
          ingredientTags.contains(ingredientFilterLabel(v).toLowerCase()))) {
    return false;
  }

  if (filters.utensils.isNotEmpty &&
      !filters.utensils
          .any((v) => utensilText.contains(normalizeAscii(v).toLowerCase()))) {
    return false;
  }

  final duration = index.durationMinutes;
  if (filters.minTimeMinutes != null &&
      duration != null &&
      duration < filters.minTimeMinutes!) {
    return false;
  }
  if (filters.maxTimeMinutes != null &&
      duration != null &&
      duration > filters.maxTimeMinutes!) {
    return false;
  }

  if (filters.inSeasonOnly && !recipe.inSeason) return false;

  final maxCarbon = filters.maxCarbonGrade;
  if (maxCarbon != null &&
      (recipe.carbon == null || recipe.carbon!.grade.index > maxCarbon.index)) {
    return false;
  }
  final maxHealth = filters.maxHealthGrade;
  if (maxHealth != null &&
      (recipe.health == null || recipe.health!.grade.index > maxHealth.index)) {
    return false;
  }
  if (filters.minRating != null &&
      (recipe.rating == null || recipe.rating! < filters.minRating!)) {
    return false;
  }
  if (filters.goalFitOnly &&
      goal != null &&
      recipeGoalFit(recipe, goal)?.level != GoalFitLevel.good) {
    return false;
  }
  if (filters.membersOnly && !recipe.byMember) return false;

  // Régimes d'un côté, types de plat de l'autre : « Plat principal » et
  // « Végétarien » donnent les plats principaux végétariens. Dans un même
  // groupe, un seul choix suffit (« Entrée » ou « Dessert »).
  if (filters.diets.isNotEmpty) {
    bool matches(String v) => matchesDiet(
        recipe, normalizeAscii(v).toLowerCase().replaceAll('-', ' '), dietText);
    final diets = filters.diets.where(isDietLabel);
    final types = filters.diets.where((v) => !isDietLabel(v));
    if (diets.isNotEmpty && !diets.any(matches)) return false;
    if (types.isNotEmpty && !types.any(matches)) return false;
  }

  // Même règle que les recommandations : étiquettes ET ingrédients (les
  // étiquettes des données sont incomplètes).
  if (filters.allergens.isNotEmpty &&
      _mentionsAny(index.allergyText, allergyKeywords(filters.allergens))) {
    return false;
  }

  return true;
}

/// Régimes ordonnés du moins au plus restrictif : une recette d'un niveau
/// convient à tous les régimes de niveau inférieur (une recette végane est
/// aussi végétarienne et pescétarienne).
enum DietLevel { carnivore, pescetarian, vegetarian, vegan }

/// Vrai pour un régime (« Végétarien », « Végan », « Sans gluten »…), faux
/// pour un type de plat (« Entrée », « Dessert »…) : le panneau de filtres
/// les sépare.
bool isDietLabel(String label) =>
    dietLevelFromLabel(label) != null ||
    normalizeAscii(label).toLowerCase().startsWith('sans ');

/// Lit un libellé de régime (« vegetarian », « Végétarien », « vegan »…).
/// Retourne `null` si le libellé n'est pas un régime reconnu.
DietLevel? dietLevelFromLabel(String raw) {
  final s = normalizeAscii(raw).toLowerCase();
  if (s.contains('vegan') || s.contains('vegetalien')) return DietLevel.vegan;
  if (s.contains('vegetar')) return DietLevel.vegetarian;
  if (s.contains('pesc')) return DietLevel.pescetarian;
  if (s.contains('carniv') || s.contains('omniv')) return DietLevel.carnivore;
  return null;
}

// Mots-clés appliqués sur un texte ASCII en minuscules. Les mots courts ou
// ambigus sont bornés (\b) pour éviter les faux positifs (« bar » dans
// « barbecue », « lieu » dans « milieu », « persil haché »…).
final _meatPattern = RegExp(
  r'(boeuf|\bveau|porc|poulet|volaille|dinde|canard|magret|agneau|dagneau|'
  r'mouton|lapin|\bpoules?\b|chapon|\bcailles?\b|pintade|\boie\b|jambon|lard|bacon|'
  r'pancetta|chorizo|saucisse|saucisson|merguez|chipolata|andouill|boudin|'
  r'\bdiots?\b|crepinette|tripes?\b|pieds? (et \d+ )?paquets|\bfoie|rognon|'
  r'viande|rosbif|rosbeef|paleron|poitrine|echine|escalope|gesier|rillette|'
  r'charcut|cervelas|salami|hot ?dog|knack|steak(?! de thon))',
);

/// Poissons, crustacés et mollusques : les allergènes du même nom et le régime
/// deviné (pescétarien) lisent ces listes.
final _fishPattern =
    wordPattern([..._fishWords, ..._crustaceanWords, ..._molluscWords]);
final _animalProductPattern = RegExp(
  r'(oeuf|lait(?! de coco| vegetal| d ?amande| de soja| d ?avoine| de riz)|'
  r'creme(?! de coco)|fromage|beurre|yaourt|miel|gruyere|emmental|parmesan|'
  r'mozzarella|feta|chevre|roquefort|camembert|reblochon|raclette|'
  r'mascarpone|ricotta|\bkiri\b|gouda|mont d ?or|pate brisee|pate feuilletee|'
  r'pate sablee|brioche)',
);

/// Devine le régime par mots-clés (titre, ingrédients, catégorie,
/// allergènes). Solution de secours, moins fiable que le régime des données.
DietLevel inferDietLevel(RecipeDisplayModel recipe) {
  final text = normalizeAscii(
    '${recipe.title} ${recipe.ingredients.join(', ')} ${recipe.category} '
    '${recipe.allergens.join(', ')}',
  ).toLowerCase();
  if (_meatPattern.hasMatch(text)) return DietLevel.carnivore;
  if (_fishPattern.hasMatch(text)) return DietLevel.pescetarian;
  if (_animalProductPattern.hasMatch(text)) return DietLevel.vegetarian;
  return DietLevel.vegan;
}

/// Régime de la recette : celui fourni par les données (`fact_recette_regime`)
/// s'il est reconnu, sinon déduit par mots-clés.
DietLevel recipeDietLevel(RecipeDisplayModel recipe) =>
    dietLevelFromLabel(recipe.diets) ?? inferDietLevel(recipe);

/// `filter` est déjà normalisé (ASCII, minuscules). Les filtres qui ne sont
/// pas des régimes (type de plat, « sans gluten »…) restent une recherche
/// textuelle dans `dietText`.
bool matchesDiet(RecipeDisplayModel recipe, String filter, String dietText) {
  final required = dietLevelFromLabel(filter);
  // « Carnivore » n'exclut rien : on cherche le mot, comme un type de plat.
  if (required == null || required == DietLevel.carnivore) {
    return dietText.contains(filter);
  }
  return recipeDietLevel(recipe).index >= required.index;
}

/// Régime exigé par plusieurs libellés (profil, filtres) : végan l'emporte ;
/// sinon pescétarien (avec « végétarien », le poisson reste permis) ;
/// sinon végétarien. `null` sans contrainte (omnivore, carnivore…).
DietLevel? requiredDietLevel(Iterable<String> labels) {
  final levels = labels.map(dietLevelFromLabel).toSet();
  for (final level in const [
    DietLevel.vegan,
    DietLevel.pescetarian,
    DietLevel.vegetarian,
  ]) {
    if (levels.contains(level)) return level;
  }
  return null;
}

/// [goal] sert au tri [RecipeSortMode.goal] (ordre gardé sans objectif).
List<RecipeDisplayModel> sortRecipes(
    List<RecipeDisplayModel> recipes, RecipeSortMode mode,
    {UserGoal? goal}) {
  final sorted = [...recipes];
  switch (mode) {
    case RecipeSortMode.relevance:
      return sorted;
    case RecipeSortMode.titleAsc:
      sorted.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      return sorted;
    case RecipeSortMode.titleDesc:
      sorted.sort(
          (a, b) => b.title.toLowerCase().compareTo(a.title.toLowerCase()));
      return sorted;
    case RecipeSortMode.durationAsc:
      sorted.sort((a, b) {
        final aMin = a.durationMinutes ?? 99999;
        final bMin = b.durationMinutes ?? 99999;
        return aMin.compareTo(bMin);
      });
      return sorted;
    case RecipeSortMode.durationDesc:
      sorted.sort((a, b) {
        final aMin = a.durationMinutes ?? -1;
        final bMin = b.durationMinutes ?? -1;
        return bMin.compareTo(aMin);
      });
      return sorted;
    case RecipeSortMode.carbonAsc:
      sorted.sort((a, b) => (a.carbon?.intensity ?? double.infinity)
          .compareTo(b.carbon?.intensity ?? double.infinity));
      return sorted;
    case RecipeSortMode.healthAsc:
      // Valeur Nutri-Score : plus elle est basse, meilleure est la recette.
      sorted.sort((a, b) => (a.health?.score.value ?? 1 << 20)
          .compareTo(b.health?.score.value ?? 1 << 20));
      return sorted;
    case RecipeSortMode.ratingDesc:
      sorted.sort((a, b) {
        final byRating = (b.rating ?? -1).compareTo(a.rating ?? -1);
        return byRating != 0
            ? byRating
            : b.ratingCount.compareTo(a.ratingCount);
      });
      return sorted;
    case RecipeSortMode.goal:
      if (goal == null) return sorted;
      final points = {
        for (final r in sorted)
          r.id: recipeGoalFit(r, goal)?.points ?? -1 << 20,
      };
      // À points égaux, l'ordre de départ (pertinence) est gardé.
      final rank = {for (var i = 0; i < sorted.length; i++) sorted[i].id: i};
      sorted.sort((a, b) {
        final byPoints = points[b.id]!.compareTo(points[a.id]!);
        return byPoints != 0 ? byPoints : rank[a.id]!.compareTo(rank[b.id]!);
      });
      return sorted;
    case RecipeSortMode.recentDesc:
      final old = DateTime.fromMillisecondsSinceEpoch(0);
      sorted.sort((a, b) => (b.createdAt ?? old).compareTo(a.createdAt ?? old));
      return sorted;
  }
}

// ── Contraintes strictes (allergies, régime) ────────────────────────────────
//
// Règle unique, utilisée par les recommandations, le filtre « Exclure un
// allergène », le choix des cartes du swipe et l'inscription.

/// Contraintes strictes du profil : allergies et régime minimal.
class SwipeConstraints {
  /// Mots (ASCII, minuscules) interdits dans les allergènes et ingrédients,
  /// cherchés en mots entiers (voir [wordPattern]).
  final Set<String> blockedKeywords;

  /// Régime minimal exigé (`null` : pas de contrainte).
  final DietLevel? minDiet;

  const SwipeConstraints({this.blockedKeywords = const {}, this.minDiet});
}

// ── Allergènes ──────────────────────────────────────────────────────────────
//
// Une seule liste : les 13 allergènes de la base (`dim_allergene.libelle`,
// sans accents ni « _ »), chacun avec les mots qui le trahissent dans les
// ingrédients (les étiquettes des données sont incomplètes). Mots en ASCII
// minuscule, au singulier : [wordPattern] reconnaît le pluriel.

const _fishWords = [
  'poisson', 'saumon', 'thon', 'cabillaud', 'colin', 'lieu', 'merlu', //
  'morue', 'haddock', 'truite', 'sole', 'bar', 'dorade', 'daurade',
  'maquereau', 'sardine', 'anchois', 'hareng', 'raie', 'lotte', 'rascasse',
  'congre', 'grondin', 'saint pierre', 'surimi',
];
const _crustaceanWords = [
  'crustace', 'crevette', 'gambas', 'langoustine', 'langouste', 'homard', //
  'crabe', 'ecrevisse', 'cigale de mer', 'fruits de mer',
];
const _molluscWords = [
  // « coques » au pluriel seulement : « fruits à coque » n'en est pas.
  'mollusque', 'moule', 'coques', 'palourde', 'telline', 'bulot', 'huitre', //
  'saint jacques', 'st jacques', 'calamar', 'encornet', 'seiche', 'poulpe',
  'vongole', 'escargot', 'bigorneau', 'fruits de mer',
];

const Map<String, List<String>> _allergenWords = {
  'arachide': ['arachide', 'cacahuete'],
  'celeri': ['celeri'],
  'crustaces': _crustaceanWords,
  'fruits a coque': [
    'fruits a coque', 'noix', 'amande', 'noisette', 'cajou', 'pistache', //
    'pecan', 'macadamia',
  ],
  'gluten': ['gluten', 'ble', 'farine', 'pain', 'pates', 'semoule', 'orge'],
  'lactose': [
    'lactose', 'lait', 'laitier', 'laitiere', 'fromage', 'beurre', 'creme', //
    'yaourt', 'mozzarella', 'parmesan',
    // Les étiquettes des données sont incomplètes (« Mac and cheese » n'est
    // marqué que gluten) : on reconnaît aussi les fromages.
    'cheddar', 'emmental', 'gruyere', 'comte', 'tomme', 'raclette',
    'reblochon', 'camembert', 'brie', 'roquefort', 'gorgonzola', 'chevre',
    'feta', 'ricotta', 'mascarpone', 'burrata', 'ghee',
  ],
  'mollusques': _molluscWords,
  'moutarde': ['moutarde'],
  'oeuf': ['oeuf'],
  'poisson': _fishWords,
  'sesame': ['sesame', 'tahini', 'tahin', 'gomasio'],
  'soja': ['soja', 'tofu', 'tempeh', 'edamame'],
  'sulfites': ['sulfite', 'vin', 'vinaigre'],
};

/// Autres noms d'un allergène : codes de l'inscription (`nuts`…, enregistrés
/// dans les profils, à ne pas renommer) et libellés courants.
const Map<String, List<String>> _allergenAliases = {
  'nuts': ['fruits a coque'],
  'seafood': ['crustaces', 'mollusques'],
  'fruits de mer': ['crustaces', 'mollusques'],
  'eggs': ['oeuf'],
  'soy': ['soja'],
  'peanuts': ['arachide'],
  'lait': ['lactose'],
};

/// Allergènes de la liste désignés par un code ou un libellé (« Œufs »,
/// « fruits_a_coque », « seafood »…), ou `null` s'il est inconnu.
List<String>? _allergenCodes(String value) {
  final singular =
      value.endsWith('s') ? value.substring(0, value.length - 1) : value;
  for (final v in {value, singular, '${value}s'}) {
    if (_allergenWords.containsKey(v)) return [v];
    final codes = _allergenAliases[v];
    if (codes != null) return codes;
  }
  return null;
}

String _allergenKey(String raw) =>
    normalizeAscii(raw).toLowerCase().replaceAll('_', ' ').trim();

/// Vrai si l'allergène (code ou libellé) fait partie de la liste.
bool isKnownAllergen(String raw) => _allergenCodes(_allergenKey(raw)) != null;

/// Mots interdits pour des allergies, qu'elles viennent de l'inscription
/// (`gluten`, `nuts`…) ou de libellés (« Fruits à coque », « Sulfites »…). Un
/// libellé inconnu est cherché tel quel.
Set<String> allergyKeywords(Iterable<String> allergies) {
  final keywords = <String>{};
  for (final raw in allergies) {
    final value = _allergenKey(raw);
    if (value.isEmpty) continue;
    final codes = _allergenCodes(value);
    if (codes == null) {
      keywords.add(value);
    } else {
      for (final code in codes) {
        keywords.addAll(_allergenWords[code]!);
      }
    }
  }
  return keywords;
}

/// Motif qui trouve l'un des [words] en mot entier, au singulier ou au
/// pluriel (s, x) : « moule » trouve « moules » mais pas « semoule », « oeuf »
/// pas « boeuf ». Texte attendu en ASCII minuscule ; une espace d'un mot vaut
/// aussi un trait d'union (« saint-pierre »).
RegExp wordPattern(Iterable<String> words) {
  final alternatives =
      words.map((w) => RegExp.escape(w).replaceAll(' ', '[ -]')).join('|');
  return RegExp('(?<![a-z])(?:$alternatives)[sx]?(?![a-z])');
}

final _keywordPatterns = <String, RegExp>{};

/// Vrai si [text] contient l'un des [keywords] en mot entier.
bool _mentionsAny(String text, Set<String> keywords) {
  if (keywords.isEmpty) return false;
  final key = (keywords.toList()..sort()).join('|');
  if (_keywordPatterns.length > 64) _keywordPatterns.clear();
  return _keywordPatterns
      .putIfAbsent(key, () => wordPattern(keywords))
      .hasMatch(text);
}

/// Contraintes strictes tirées des préférences du profil.
SwipeConstraints constraintsFromPreferences(UserPreferences prefs) =>
    SwipeConstraints(
      blockedKeywords: allergyKeywords(prefs.allergies),
      minDiet: requiredDietLevel([if (prefs.diet != null) prefs.diet!]),
    );

/// Faux amis réduits à leur plante avant de chercher les allergènes : « lait
/// de soja » n'est pas du lactose mais reste du soja, « noix de coco » n'est
/// pas un fruit à coque, « beurre de cacahuète » reste de l'arachide.
final _falseFriends = RegExp(
  r"(?:lait|creme|yaourt) (?:de |d )?(coco|soja|amande|avoine|riz)|noix de (coco|muscade)|beurre de (cacahuete)",
);

/// Étiquettes d'allergènes et ingrédients, en ASCII minuscule, faux amis
/// retirés.
String _allergyText(RecipeDisplayModel recipe) => normalizeAscii(
        '${recipe.allergens.join(', ')} ${recipe.ingredients.join(', ')}')
    .toLowerCase()
    .replaceAll(RegExp("['’]"), ' ')
    .replaceAll('_', ' ')
    .replaceAllMapped(_falseFriends, (m) => ' ${m[1] ?? m[2] ?? m[3]} ');

/// Vrai si la recette respecte les allergies et le régime. Lit les
/// ingrédients en plus des étiquettes d'allergènes, souvent incomplètes dans
/// les données.
bool isRecipeAllowed(RecipeDisplayModel recipe, SwipeConstraints constraints) {
  if (_mentionsAny(_indexOf(recipe).allergyText, constraints.blockedKeywords)) {
    return false;
  }
  final minDiet = constraints.minDiet;
  if (minDiet != null && recipeDietLevel(recipe).index < minDiet.index) {
    return false;
  }
  return true;
}

/// Recettes compatibles avec les allergies et le régime du profil (jamais
/// assouplis), puis avec les régimes choisis dans les filtres
/// (`selectedDietFilters`) s'il en reste.
List<RecipeDisplayModel> buildRecommendedRecipes(
  List<RecipeDisplayModel> source,
  UserPreferences prefs, {
  Set<String> selectedDietFilters = const {},
}) {
  final constraints = constraintsFromPreferences(prefs);
  final allowed = source.where((r) => isRecipeAllowed(r, constraints)).toList();
  final selected = requiredDietLevel(selectedDietFilters);
  if (selected == null) return allowed;
  final withFilters =
      allowed.where((r) => recipeDietLevel(r).index >= selected.index).toList();
  return withFilters.isNotEmpty ? withFilters : allowed;
}
