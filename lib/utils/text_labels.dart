// Briques communes de nettoyage des libellés venant des données.

/// Retire les guillemets parasites et normalise les espaces.
String stripQuotesAndSpaces(String value) {
  return value
      .replaceAll('"""', '')
      .replaceAll('"', '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Libellé de type de plat homogène : minuscules, `_`/`-` remplacés par des
/// espaces, faute « apperitif » corrigée.
String normalizeTypeLabel(String rawType) {
  final normalized = rawType
      .trim()
      .toLowerCase()
      .replaceAll('_', ' ')
      .replaceAll('-', ' ')
      .replaceAll(RegExp(r'\s+'), ' ');
  if (normalized == 'apperitif') return 'aperitif';
  return normalized;
}

String _capitalize(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Types de plat des données (sans accents) et leur libellé affiché.
const Map<String, String> _typeLabels = {
  'plat principal': 'Plat principal',
  'entree': 'Entrée',
  'aperitif': 'Apéritif',
  'petit dejeuner': 'Petit-déjeuner',
  'dessert': 'Dessert',
  'snack': 'Snack',
  'accompagnement': 'Accompagnement',
  'boisson': 'Boisson',
  'sauce': 'Sauce',
  'gouter': 'Goûter',
  'amuse gueule': 'Amuse-gueule',
};

/// Type de plat à afficher (« entree » → « Entrée », « petit_dejeuner » →
/// « Petit-déjeuner »), ou chaîne vide si le type est absent ou générique
/// (« recette »).
String typeDisplayLabel(String rawType) {
  final key = normalizeTypeLabel(rawType);
  if (key.isEmpty || key == 'recette') return '';
  return _typeLabels[key] ?? _capitalize(key);
}

/// Régimes des données (en anglais ou en français) et leur libellé affiché.
const Map<String, String> _dietLabels = {
  'vegetarian': 'Végétarien',
  'vegetarien': 'Végétarien',
  'végétarien': 'Végétarien',
  'vegan': 'Végan',
  'végan': 'Végan',
  'vegetalien': 'Végan',
  'végétalien': 'Végan',
  'pescetarian': 'Pescétarien',
  'pescatarian': 'Pescétarien',
  'pescetarien': 'Pescétarien',
  'pescétarien': 'Pescétarien',
  'carnivore': 'Carnivore',
  'omnivore': 'Omnivore',
  'flexitarian': 'Flexitarien',
  'flexitarien': 'Flexitarien',
};

/// Régime à afficher (« vegetarian » → « Végétarien »), ou chaîne vide.
String dietDisplayLabel(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return '';
  return _dietLabels[value.toLowerCase()] ?? _capitalize(value);
}

/// Allergènes des données (codes sans accents) et leur libellé affiché.
const Map<String, String> _allergenLabels = {
  'fruits a coque': 'Fruits à coque',
  'crustaces': 'Crustacés',
  'oeuf': 'Œuf',
  'oeufs': 'Œufs',
  'celeri': 'Céleri',
  'sesame': 'Sésame',
};

/// Allergène à afficher (« fruits_a_coque » → « Fruits à coque »), ou chaîne
/// vide.
String allergenDisplayLabel(String raw) {
  final key = raw
      .trim()
      .toLowerCase()
      .replaceAll('_', ' ')
      .replaceAll(RegExp(r'\s+'), ' ');
  if (key.isEmpty) return '';
  return _allergenLabels[key] ?? _capitalize(key);
}
