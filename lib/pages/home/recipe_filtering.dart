import '../../models/user.dart' show UserPreference;
import '../../services/goal_fit.dart';
import '../../utils/text_labels.dart';
import 'home_models.dart';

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
  'Sans gluten',
  'Sans lactose',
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

String normalizeAscii(String input) {
  var s = input;
  const repl = {
    'à': 'a',
    'á': 'a',
    'â': 'a',
    'ä': 'a',
    'ã': 'a',
    'å': 'a',
    'ç': 'c',
    'è': 'e',
    'é': 'e',
    'ê': 'e',
    'ë': 'e',
    'ì': 'i',
    'í': 'i',
    'î': 'i',
    'ï': 'i',
    'ñ': 'n',
    'ò': 'o',
    'ó': 'o',
    'ô': 'o',
    'ö': 'o',
    'õ': 'o',
    'ù': 'u',
    'ú': 'u',
    'û': 'u',
    'ü': 'u',
    'ý': 'y',
    'ÿ': 'y',
    'œ': 'oe',
    'æ': 'ae',
    'À': 'A',
    'Â': 'A',
    'Ä': 'A',
    'Ç': 'C',
    'É': 'E',
    'È': 'E',
    'Ê': 'E',
    'Ë': 'E',
    'Î': 'I',
    'Ï': 'I',
    'Ô': 'O',
    'Ö': 'O',
    'Ù': 'U',
    'Û': 'U',
    'Ü': 'U',
    'Œ': 'OE',
    'Æ': 'AE',
    'Ã©': 'e',
    'Ã¨': 'e',
    'Ãª': 'e',
    'Ã«': 'e',
    'Ã ': 'a',
    'Ã¢': 'a',
    'Ã§': 'c',
    'Ã®': 'i',
    'Ã¯': 'i',
    'Ã´': 'o',
    'Ã¶': 'o',
    'Ã¹': 'u',
    'Ã»': 'u',
    'Ã¼': 'u',
    'Å“': 'oe',
  };
  repl.forEach((k, v) => s = s.replaceAll(k, v));
  return s;
}

String ingredientFilterLabel(String raw) {
  final cleaned = normalizeAscii(raw)
      .toLowerCase()
      .replaceAll('"', ' ')
      .replaceAll(RegExp(r'[0-9]+([.,][0-9]+)?'), ' ')
      .replaceAll(RegExp(r'[^a-z\s-]'), ' ')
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
    'huile olive': 'Huile d olive',
    'huile dolive': 'Huile d olive',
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
    final pattern = RegExp(
      '(^|\\s)${RegExp.escape(entry.key)}(\\s|\$)',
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
    'environ',
    'denviron',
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
      .toList();

  if (words.isEmpty) return '';
  final label = words.take(2).join(' ');
  return label[0].toUpperCase() + label.substring(1);
}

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
          r.ingredients,
          r.utensils,
          r.diets,
          r.allergens,
          r.occasions,
          // Sans accents : « epinard » trouve « Épinards crémeux ».
        ].map((v) => normalizeAscii(v.toLowerCase())).toList(growable: false),
        ingredientTags = r.ingredients
            .split(',')
            .map(ingredientFilterLabel)
            .where((v) => v.isNotEmpty)
            .map((v) => v.toLowerCase())
            .toSet(),
        utensilText = normalizeAscii(r.utensils).toLowerCase(),
        dietText = normalizeAscii('${r.category} ${r.diets}').toLowerCase(),
        allergenText =
            normalizeAscii(r.allergens).toLowerCase().replaceAll('_', ' '),
        durationMinutes = parseDurationMinutes(r.duration);

  final List<String> searchFields;
  final Set<String> ingredientTags;
  final String utensilText;
  final String dietText;
  final String allergenText;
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
  final allergenText = index.allergenText;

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
    final regimes = filters.diets.where(isDietRegime);
    final types = filters.diets.where((v) => !isDietRegime(v));
    if (regimes.isNotEmpty && !regimes.any(matches)) return false;
    if (types.isNotEmpty && !types.any(matches)) return false;
  }

  if (filters.allergens.isNotEmpty &&
      filters.allergens.any((v) => allergenText
          .contains(normalizeAscii(v).toLowerCase().replaceAll('_', ' ')))) {
    return false;
  }

  return true;
}

/// Régimes ordonnés du moins au plus restrictif : une recette d'un niveau
/// convient à tous les régimes de niveau inférieur (une recette végane est
/// aussi végétarienne et pescétarienne).
enum DietLevel { carnivore, pescetarian, vegetarian, vegan }

/// Vrai pour un régime (« Végétarien », « Vegan », « Sans gluten »…), faux
/// pour un type de plat (« Entrée », « Dessert »…) : le panneau de filtres
/// les sépare.
bool isDietRegime(String label) =>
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
final _fishPattern = RegExp(
  r'(poisson|saumon|\bthon|cabillaud|colin|\blieu\b|merlu|morue|haddock|'
  r'truite|\bsole\b|\bbar\b|dorade|daurade|maquereau|sardine|anchois|hareng|'
  r'\braies?\b|lotte|rascasse|congre|grondin|saint-pierre|crevette|gambas|'
  r'langoustine|homard|crabe|moules?\b|\bcoques\b|palourde|telline|bulot|'
  r'huitre|saint jacques|st jacques|calamar|encornet|seiche|poulpe|surimi|'
  r'fruits de mer|vongole|fumet de poisson|cigale de mer)',
);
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
    '${recipe.title} ${recipe.ingredients} ${recipe.category} ${recipe.allergens}',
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
  final required = _requiredLevelForFilter(filter);
  if (required == null) return dietText.contains(filter);
  return recipeDietLevel(recipe).index >= required.index;
}

DietLevel? _requiredLevelForFilter(String filter) {
  if (filter.contains('vegan') || filter.contains('vegetalien')) {
    return DietLevel.vegan;
  }
  if (filter.contains('vegetar')) return DietLevel.vegetarian;
  if (filter.contains('pesc')) return DietLevel.pescetarian;
  return null;
}

int? parseDurationMinutes(String duration) {
  final match = RegExp(r'(\d+)').firstMatch(duration);
  if (match == null) return null;
  return int.tryParse(match.group(1)!);
}

/// [goal] sert au tri [RecipeSortMode.objectif] (ordre gardé sans objectif).
List<Recipe> sortRecipes(List<Recipe> recipes, RecipeSortMode mode,
    {UserGoal? goal}) {
  final sorted = [...recipes];
  switch (mode) {
    case RecipeSortMode.pertinence:
      return sorted;
    case RecipeSortMode.titreAsc:
      sorted.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
      return sorted;
    case RecipeSortMode.titreDesc:
      sorted.sort(
          (a, b) => b.title.toLowerCase().compareTo(a.title.toLowerCase()));
      return sorted;
    case RecipeSortMode.tempsAsc:
      sorted.sort((a, b) {
        final aMin = parseDurationMinutes(a.duration) ?? 99999;
        final bMin = parseDurationMinutes(b.duration) ?? 99999;
        return aMin.compareTo(bMin);
      });
      return sorted;
    case RecipeSortMode.tempsDesc:
      sorted.sort((a, b) {
        final aMin = parseDurationMinutes(a.duration) ?? -1;
        final bMin = parseDurationMinutes(b.duration) ?? -1;
        return bMin.compareTo(aMin);
      });
      return sorted;
    case RecipeSortMode.carboneAsc:
      sorted.sort((a, b) => (a.carbon?.intensity ?? double.infinity)
          .compareTo(b.carbon?.intensity ?? double.infinity));
      return sorted;
    case RecipeSortMode.santeAsc:
      // Valeur Nutri-Score : plus elle est basse, meilleure est la recette.
      sorted.sort((a, b) => (a.health?.score.value ?? 1 << 20)
          .compareTo(b.health?.score.value ?? 1 << 20));
      return sorted;
    case RecipeSortMode.noteDesc:
      sorted.sort((a, b) {
        final byRating = (b.rating ?? -1).compareTo(a.rating ?? -1);
        return byRating != 0
            ? byRating
            : b.ratingCount.compareTo(a.ratingCount);
      });
      return sorted;
    case RecipeSortMode.objectif:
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

/// Recettes compatibles avec les allergies/régime du profil et les régimes
/// choisis dans les filtres (`selectedDietFilters`). Retourne `source` si
/// rien ne correspond.
List<RecipeDisplayModel> buildRecommendedRecipes(
  List<RecipeDisplayModel> source,
  List<UserPreference> prefs, {
  Set<String> selectedDietFilters = const {},
}) {
  if (source.isEmpty) return const [];

  final blockedKeywords = <String>{};
  final regimeKeywords = <String>{};

  for (final p in prefs) {
    final label = normalizeAscii(p.label).toLowerCase();
    final values = normalizeAscii(p.value)
        .toLowerCase()
        .split(RegExp(r'[,;/|]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty);
    if (label.contains('allerg') || label.contains('intoler')) {
      blockedKeywords.addAll(values);
    } else if (label.contains('regime') || label.contains('régime')) {
      regimeKeywords.addAll(values);
    }
  }

  bool violatesAllergens(RecipeDisplayModel r) {
    if (blockedKeywords.isEmpty) return false;
    final text =
        normalizeAscii('${r.allergens} ${r.ingredients}').toLowerCase();
    return blockedKeywords.any((k) => k.isNotEmpty && text.contains(k));
  }

  bool violatesRegime(RecipeDisplayModel r) {
    if (regimeKeywords.isEmpty) return false;
    final vegan = regimeKeywords.any(
      (k) => k.contains('vegan') || k.contains('vegetalien'),
    );
    final vegetarian = regimeKeywords.any((k) => k.contains('vegetar'));
    final pescetarian = regimeKeywords.any(
      (k) => k.contains('pesc') || k.contains('poisson'),
    );
    // Végétarien + pescétarien : le poisson reste autorisé.
    final required = vegan
        ? DietLevel.vegan
        : pescetarian
            ? DietLevel.pescetarian
            : vegetarian
                ? DietLevel.vegetarian
                : null;
    if (required == null) return false;
    return recipeDietLevel(r).index < required.index;
  }

  // Si l'utilisateur a choisi un régime dans les filtres UI, on l'applique aussi ici.
  final selectedDiets =
      selectedDietFilters.map((d) => normalizeAscii(d).toLowerCase()).toSet();
  if (selectedDiets.any((d) => d.contains('vegetar'))) {
    regimeKeywords.add('vegetarien');
  }
  if (selectedDiets
      .any((d) => d.contains('vegan') || d.contains('vegetalien'))) {
    regimeKeywords.add('vegan');
  }
  if (selectedDiets.any((d) => d.contains('pesc'))) {
    regimeKeywords.add('pescetarien');
  }

  final filtered =
      source.where((r) => !violatesAllergens(r) && !violatesRegime(r)).toList();
  if (filtered.isNotEmpty) return filtered;
  return source;
}
