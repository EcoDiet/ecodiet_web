import 'recipe_text.dart' show fixMojibake;

/// Normalisation d'une ligne d'ingrédient avant d'y appliquer les règles de
/// saison et de carbone. Copie de `scripts/texte_ingredient.py` : toute
/// modification doit être faite des deux côtés (vérifié par
/// `test/rules/ingredient_rules_parity_test.dart`).

const _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ç': 'c', //
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ì': 'i', 'í': 'i', 'î': 'i', //
  'ï': 'i', 'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', //
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ÿ': 'y', 'œ': 'oe', //
  'æ': 'ae',
};

final _quotes = RegExp('["\'’`\\\\]');

/// Apostrophes perdues dans les données : « jaunes doeuf », « lhuile dolive ».
final _apostrophe = RegExp(
    r'\b([dl])(oeufs?|agneau|huitres?|huile|olive|arachide|ail|eau|epices?|oignons?)\b');
final _spaces = RegExp(r'\s+');
final _alternative = RegExp(r'\(| ou ');

/// Retire les accents en gardant la casse (« Épinards » → « Epinards »,
/// « œuf » → « oeuf ») : la seule table d'accents de l'app.
String removeAccents(String text) {
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    final plain = _accents[char];
    if (plain != null) {
      buffer.write(plain);
      continue;
    }
    final lower = char.toLowerCase();
    final plainLower = lower == char ? null : _accents[lower];
    buffer.write(plainLower == null ? char : plainLower.toUpperCase());
  }
  return buffer.toString();
}

/// Texte en minuscules, accents conservés (règles « brutes », comme « maïs »).
String lowerIngredient(String raw) => fixMojibake(raw).toLowerCase();

/// Minuscules, sans accents ni guillemets, espaces simples.
String normalizeIngredient(String raw) {
  return removeAccents(lowerIngredient(raw))
      .replaceAll(_quotes, ' ')
      .replaceAllMapped(_apostrophe, (m) => '${m[1]} ${m[2]}')
      .replaceAll(_spaces, ' ')
      .trim();
}

/// Partie avant une alternative : « 2 tomates (ou 1 boîte) » → « 2 tomates ».
String mainClause(String text) {
  final match = _alternative.firstMatch(text);
  final head = (match == null ? text : text.substring(0, match.start)).trim();
  return head.isEmpty ? text : head;
}
