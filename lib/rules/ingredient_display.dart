import '../utils/text_labels.dart';
import 'filter_labels.dart' show normalizeAscii;
import 'recipe_text.dart' show fixMojibake, frenchRecipeText;

// Texte des ingrédients d'une recette : lignes de la fiche, nom court et clé.
//
// Les libellés bruts ressemblent à « "2 cuillères à café d huile dolive" »
// ou « 350 g de poulet coupé en dés » : on garde « Huile d'olive » et
// « Poulet ».

// `\b` ignore les lettres accentuées en Dart : on borne les mots à la main.
const _l = r"a-zà-ÿœ";
const _b = "(?<![$_l])"; // début de mot
const _e = "(?![$_l])"; // fin de mot

/// Unités toujours suivies de l'ingrédient (« 2 gousses d ail »).
const _size =
    "petite?s?|petits|grande?s?|grosses?|gros|moyen(ne)?s?|bonne?s?|belles?|beaux?|"
    "rases?|bomb[ée]es?|pleines?|g[ée]n[ée]reuse?s?";

final _unitPrefix = RegExp(
  "^(($_size) )?(cuill[eè]res?|c\\.? ?[àa] ?[sc]\\.?|cs|cc|kg|mg|gr|grammes?|g|ml|cl|dl|l|litres?|"
  "verres?|bols?|tasses?|bo[iî]tes?|bouteilles?|sachets?|pinc[ée]es?|gousses?|"
  "tranches?|morceaux?|bouquets?|branches?|brins?|poign[ée]es?|rouleaux?|"
  "pots?|paquets?|barquettes?|briques?|cubes?|doses?|louches?|blocs?)$_e"
  "( ($_size))?( [àa] (soupe|caf[ée]|th[ée]))?( ($_size))?$_e ?",
);

/// Mots qui ne sont une unité que suivis de « de » (« une noix de beurre »,
/// mais « noix » seule est un ingrédient).
final _unitBeforeDe = RegExp(
  "^(noix|noisettes?|feuilles?|filets?|bottes?|zestes?|traits?|tiges?|"
  "t[eê]tes?|grappes?|quartiers?|lamelles?|d[ée]s) (?=(de|d|du|des)$_e)",
);

final _article =
    RegExp("^(un|une|des|du|de la|de l|de|d|l|le|la|les|quelques)$_e ?");

/// Fin de libellé à couper : précisions, découpe, quantités secondaires.
final _descriptor = RegExp(
  "\\s*([,(;:]|$_b(ou|soit|environ|finement|grossi[eè]rement|"
  "coup[ée]e?s?|hach[ée]e?s?|[ée]minc[ée]e?s?|r[âa]p[ée]e?s?|pel[ée]e?s?|"
  "moulue?s?|pil[ée]e?s?|fondue?s?|ramollie?s?|concass[ée]e?s?|piqu[ée]e?s?|"
  "pr[ée]par[ée]e?s?|mix[ée]e?s?|dilu[ée]e?s?|tremp[ée]e?s?|roul[ée]e?s?|pr[ée]cuite?s?|"
  "entiers?|enti[eè]res?|plut[ôo]t|dans|au go[uû]t|[àa] votre go[uû]t|"
  "moyen(ne)?s?|bien fra[iî]che?s?|"
  "en (d[ée]s|rondelles|morceaux|lamelles|tranches|cubes|conserve|poudre|bo[iî]te)|"
  "de taille|selon|facultatif|pour (la|le|les|l)|[àa] temp[ée]rature|"
  "bien m[uû]re?s?|de pr[ée]f[ée]rence|si possible|type)$_e).*\$",
);

final _elision = RegExp("$_b([dl]) (?=[aeiouyhéèêàâîôû])");

/// Libellé d'ingrédient lisible, accents conservés (« Huile d'olive »).
/// Chaîne vide si rien d'exploitable (« 8 kg »).
String ingredientDisplayName(String raw) {
  // Apostrophes remplacées par des espaces pour simplifier les motifs ;
  // les données en ont déjà perdu (« d huile dolive », « denviron »).
  var s = stripQuotesAndSpaces(raw)
      .toLowerCase()
      .replaceAll(RegExp("['’`]"), ' ')
      .replaceAllMapped(RegExp("${_b}d(olive|auvergne|ail|oignon|agneau)$_e"),
          (m) => 'd ${m[1]}')
      .replaceAll(RegExp("${_b}denviron$_e"), 'environ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  // Quantités, unités et articles en tête, parfois répétés (« 1 kg 500 g de »).
  for (var i = 0; i < 6; i++) {
    final before = s;
    s = s
        .replaceFirst(RegExp(r'^[\d½¼¾⅓⅔.,/x×\s-]+'), '')
        .replaceFirst(_unitPrefix, '')
        .replaceFirst(_unitBeforeDe, '')
        .replaceFirst(_article, '')
        .trim();
    if (s == before) break;
  }

  s = s.replaceFirst(_descriptor, '').trim();
  // Quantité secondaire après le nom (« filet mignon de porc de 600 g »).
  s = s.replaceFirst(RegExp("($_b(de|d|à|a))? ?\\d.*\$"), '').trim();
  s = s.replaceAllMapped(_elision, (m) => "${m[1]}'");
  if (s.length < 2 || RegExp(r'\d').hasMatch(s)) return '';
  return capitalizeFirst(s);
}

/// Ligne d'ingrédient complète, quantité comprise (« 2 cuillères à café
/// d'huile d'olive »). Vide s'il n'y a pas d'ingrédient (« 8 kg »).
String ingredientLine(String raw) {
  if (ingredientDisplayName(raw).isEmpty) return '';
  // Apostrophes gardées (« c'est mieux ») ; celles perdues par les données
  // (« d huile dolive ») sont rétablies plus bas.
  var s = stripQuotesAndSpaces(raw)
      .replaceAll(RegExp("[’`]"), "'")
      .replaceAllMapped(RegExp("${_b}d(olive|auvergne|ail|oignon|agneau)$_e"),
          (m) => 'd ${m[1]}')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  s = s.replaceAllMapped(
      RegExp("$_b([dlDL]) (?=[aeiouyhéèêàâîôûAEIOUYH])"), (m) => "${m[1]}'");
  // Parenthèse ouverte par le découpage des données : on la referme.
  if (s.contains('(') && !s.contains(')')) s = '$s)';
  return s[0].toUpperCase() + s.substring(1);
}

/// Lignes d'ingrédients affichées par la fiche et le détail du swipe :
/// encodage réparé, apostrophes et décimales à la française, lignes vides et
/// doublons retirés.
List<String> recipeIngredientLines(Iterable<String> lines) {
  final seen = <String>{};
  final out = <String>[];
  for (final raw in lines) {
    final line = frenchRecipeText(ingredientLine(fixMojibake(raw)));
    if (line.isEmpty || !seen.add(line.toLowerCase())) continue;
    out.add(line);
  }
  return out;
}

/// Mots en -s qui ne sont pas des pluriels.
const _invariable = {'gros', 'ananas', 'os', 'sans', 'dans', 'tapas', 'anis'};

/// Clé stable d'un ingrédient : ASCII, minuscules, pluriels simples
/// ramenés au singulier (« Tomates » et « tomate » donnent `tomate`).
String ingredientKey(String raw) {
  final display = ingredientDisplayName(raw);
  if (display.isEmpty) return '';
  final ascii = normalizeAscii(display.toLowerCase()).replaceAll("'", ' ');
  return ascii.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).map((w) {
    if (w.length > 3 && w.endsWith('eaux')) return w.substring(0, w.length - 1);
    if (_invariable.contains(w)) return w;
    if (w.length > 3 &&
        w.endsWith('s') &&
        !w.endsWith('ss') &&
        !w.endsWith('is') &&
        !w.endsWith('us')) {
      return w.substring(0, w.length - 1);
    }
    return w;
  }).join(' ');
}
