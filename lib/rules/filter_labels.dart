import '../utils/text_labels.dart';
import 'ingredient_text.dart' show removeAccents;
import 'recipe_text.dart' show fixMojibake, frenchRecipeText;

// Libellés des filtres : nom court d'un ingrédient, retrait et remise des
// accents. Les filtres eux-mêmes sont dans recipe_filtering.dart.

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
