// Brouillon d'une recette publiée par un utilisateur : écriture des lignes
// d'ingrédients, scores calculés en direct et suggestions d'ingrédients.
// Fonctions pures, testables sans widget.
//
// Une recette publiée est notée exactement comme celles du catalogue : ses
// lignes (« 200 g de tomate ») passent par le même CarbonCalculator et le même
// SeasonCalendar. Les quantités saisies rendent juste l'estimation plus sûre.

import 'carbon_calculator.dart';
import 'nutrition_calculator.dart';
import 'season_calendar.dart';

/// Unité d'une ligne d'ingrédient, avec son libellé dans le formulaire.
enum IngredientUnit {
  gram('g'),
  kilogram('kg'),
  milliliter('ml'),
  centiliter('cl'),
  liter('l'),
  tablespoon('c. à soupe'),
  teaspoon('c. à café'),
  pinch('pincée(s)'),
  piece('pièce(s)');

  const IngredientUnit(this.label);
  final String label;
}

/// « 2 », « 1,5 » : la virgule est lue par le calculateur comme le point.
String formatQuantity(double quantity) {
  if (quantity == quantity.roundToDouble()) return quantity.toInt().toString();
  return quantity
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceAll('.', ',');
}

/// Lit une quantité tapée (« 1,5 », « 2 », « 1/2 »). `null` si vide ou invalide.
double? parseQuantity(String text) {
  final t = text.trim().replaceAll(',', '.');
  if (t.isEmpty) return null;
  final fraction = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(t);
  if (fraction != null) {
    final d = int.parse(fraction[2]!);
    return d == 0 ? null : int.parse(fraction[1]!) / d;
  }
  final value = double.tryParse(t);
  return (value == null || value <= 0 || value.isNaN) ? null : value;
}

final _vowel = RegExp(r'^[aeiouyàâäéèêëîïôöùûüœ]', caseSensitive: false);

/// « de farine », « d'oignon », « d'huile ».
String _withDe(String name) =>
    (_vowel.hasMatch(name) || name.toLowerCase().startsWith('huile'))
        ? "d'$name"
        : 'de $name';

/// Met le premier mot au pluriel (« gousse d'ail » → « gousses d'ail »).
String pluralizeFirstWord(String name) {
  final space = name.indexOf(' ');
  final first = space < 0 ? name : name.substring(0, space);
  final rest = space < 0 ? '' : name.substring(space);
  final lower = first.toLowerCase();
  String plural;
  if (RegExp(r'[sxz]$').hasMatch(lower)) {
    plural = first;
  } else if (lower.endsWith('eau') || lower.endsWith('eu')) {
    plural = '${first}x';
  } else {
    plural = '${first}s';
  }
  return '$plural$rest';
}

/// Ligne d'ingrédient telle qu'elle sera publiée et affichée :
/// « 200 g de farine », « 2 cuillères à soupe d'huile », « 3 tomates », « sel ».
String ingredientLine(double? quantity, IngredientUnit unit, String name) {
  final n = name.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (n.isEmpty) return '';
  if (quantity == null) return n;
  final q = formatQuantity(quantity);
  final many = quantity > 1;
  switch (unit) {
    case IngredientUnit.piece:
      return '$q ${many ? pluralizeFirstWord(n) : n}';
    case IngredientUnit.tablespoon:
      return '$q ${many ? 'cuillères' : 'cuillère'} à soupe ${_withDe(n)}';
    case IngredientUnit.teaspoon:
      return '$q ${many ? 'cuillères' : 'cuillère'} à café ${_withDe(n)}';
    case IngredientUnit.pinch:
      return '$q ${many ? 'pincées' : 'pincée'} ${_withDe(n)}';
    case IngredientUnit.gram:
    case IngredientUnit.kilogram:
    case IngredientUnit.milliliter:
    case IngredientUnit.centiliter:
    case IngredientUnit.liter:
      return '$q ${unit.label} ${_withDe(n)}';
  }
}

/// Comment le calcul carbone voit une ligne.
enum LineStatus {
  /// Produit Agribalyse trouvé : la ligne compte dans le score.
  recognized,

  /// Eau, sel, bouillon… : ignorée, sans pénaliser le score.
  negligible,

  /// Aucun produit trouvé : la ligne fait baisser la part d'ingrédients
  /// reconnus, et sous 75 % le score n'est pas affiché.
  unknown,
}

LineStatus lineStatus(String line, {CarbonCalculator? calculator}) {
  final impact = (calculator ?? CarbonCalculator.instance).analyse(line);
  if (impact == null || impact.hasUnknownWeight) return LineStatus.unknown;
  return impact.isNegligible ? LineStatus.negligible : LineStatus.recognized;
}

/// Scores d'un brouillon, recalculés à chaque frappe.
class DraftScores {
  const DraftScores({
    required this.carbon,
    required this.season,
    required this.recognized,
    required this.counted,
    this.health,
  });

  /// Valeurs nutritionnelles et score santé ; `null` comme pour [carbon].
  final RecipeNutrition? health;

  /// `null` si trop d'ingrédients sont inconnus (voir [CarbonCalculator.minCoverage]).
  final RecipeCarbon? carbon;

  /// `null` si la recette n'a aucun produit frais de saison à juger.
  final RecipeSeason? season;

  /// Lignes reconnues, sur les lignes qui comptent (hors eau, sel…).
  final int recognized;
  final int counted;
}

DraftScores scoreDraft(
  List<String> lines, {
  required int month,
  CarbonCalculator? calculator,
  SeasonCalendar? calendar,
  NutritionCalculator? nutrition,
}) {
  final calc = calculator ?? CarbonCalculator.instance;
  var recognized = 0, counted = 0;
  for (final line in lines) {
    switch (lineStatus(line, calculator: calc)) {
      case LineStatus.recognized:
        recognized++;
        counted++;
      case LineStatus.unknown:
        counted++;
      case LineStatus.negligible:
        break;
    }
  }
  return DraftScores(
    carbon: calc.evaluate(lines),
    season: (calendar ?? SeasonCalendar.instance).evaluate(lines, month),
    recognized: recognized,
    counted: counted,
    health: (nutrition ?? NutritionCalculator.instance)
        .evaluate(lines, carbon: calc),
  );
}

final _leadingQuantity = RegExp(
  r'^\s*(?:\d+(?:[.,]\d+)?(?:\s*/\s*\d+)?|un|une|deux|trois|quatre|quelques|demi|½|¼|¾)?\s*',
  caseSensitive: false,
);
final _leadingUnit = RegExp(
  r'^(?:kg|kilos?|g|gr|grammes?|mg|ml|cl|dl|l|litres?|'
  r'cuill[èe]res?\s+[àa]\s+(?:soupe|caf[ée])|c\.?\s*[àa]\s*[sc]\.?|'
  r'pinc[ée]es?|gousses?|brins?|branches?|feuilles?|tiges?|bouquets?|bottes?|'
  r'tranches?|bo[iî]tes?|sachets?|verres?|tasses?|bols?|poign[ée]es?|cubes?|'
  r'pots?|briques?|bouteilles?|barquettes?|paquets?|tablettes?|morceaux?|'
  r'zestes?|traits?|filets?|noix|noisettes?)\s+',
  caseSensitive: false,
);
final _leadingArticle =
    RegExp(r'''^(?:de\s+|d['’]\s*|des\s+|du\s+|de\s+la\s+|la\s+|le\s+|les\s+)''',
        caseSensitive: false);
// Fin du nom : ponctuation, alternative (« ou »), usage (« pour »), ou une
// nouvelle quantité (« courge butternut de 1 kg »).
final _cut = RegExp(
    r'''[,(;:"]|\s+ou\s+|\s+pour\s+|\s+\+|\s+(?:de\s+|d['’]environ\s+|environ\s+)?\d''');
final _startsWithLetter = RegExp(r'^[a-zàâäéèêëîïôöùûüçœ]');

/// Nom du produit d'une ligne du catalogue : « 3 cuillères à soupe de sauce
/// nuoc mam » → « sauce nuoc mam ». `null` si rien d'exploitable.
String? productName(String line) {
  var t = line.toLowerCase().trim();
  t = t.replaceFirst(_leadingQuantity, '');
  t = t.replaceFirst(_leadingUnit, '');
  t = t.replaceFirst(_leadingArticle, '');
  final cut = _cut.firstMatch(t);
  if (cut != null) t = t.substring(0, cut.start);
  t = t.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (t.length < 3 || t.length > 40 || !_startsWithLetter.hasMatch(t)) {
    return null;
  }
  return t;
}

/// Suggestions pour le champ « ingrédient » : les produits des recettes du
/// catalogue et du calendrier de saison, du plus fréquent au plus rare. Seuls
/// ceux que le calcul carbone reconnaît sont gardés : choisir une suggestion
/// donne toujours une ligne notée.
List<String> ingredientSuggestions(
  Iterable<String> catalogueLines, {
  Iterable<String> seasonNames = const [],
  CarbonCalculator? calculator,
  int limit = 600,
}) {
  final calc = calculator ?? CarbonCalculator.instance;
  final counts = <String, int>{};
  for (final line in catalogueLines) {
    final name = productName(line);
    if (name != null) counts[name] = (counts[name] ?? 0) + 1;
  }
  for (final raw in seasonNames) {
    final name = raw.trim().toLowerCase();
    if (name.length >= 3) counts[name] = (counts[name] ?? 0) + 1;
  }
  final kept = counts.keys
      .where((name) => calc.analyse('100 g ${_withDe(name)}') != null)
      .toList()
    ..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : a.compareTo(b);
    });
  return kept.take(limit).toList();
}

/// Suggestions qui correspondent à ce qui est tapé : d'abord celles qui
/// commencent par le texte, puis celles qui le contiennent. Sans accents ni
/// majuscules (« creme » trouve « crème fraîche »).
List<String> matchingSuggestions(
  List<String> suggestions,
  String typed, {
  int max = 8,
}) {
  final q = _fold(typed.trim());
  if (q.isEmpty) return const [];
  final starts = <String>[], contains = <String>[];
  for (final s in suggestions) {
    final f = _fold(s);
    if (f.startsWith(q)) {
      starts.add(s);
    } else if (f.contains(q)) {
      contains.add(s);
    }
    if (starts.length >= max) break;
  }
  return [...starts, ...contains].take(max).toList();
}

String _fold(String s) {
  const from = 'àâäéèêëîïôöùûüçœ';
  const to = 'aaaeeeeiioouuuco';
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = from.indexOf(c);
    b.write(i < 0 ? c : to[i]);
  }
  return b.toString();
}
