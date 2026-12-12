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

/// Première lettre en majuscule, le reste inchangé.
String capitalizeFirst(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Première lettre en minuscule, le reste inchangé.
String uncapitalizeFirst(String s) =>
    s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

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
  return _typeLabels[key] ?? capitalizeFirst(key);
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
  return _dietLabels[value.toLowerCase()] ?? capitalizeFirst(value);
}

/// Message d'un envoi refusé ou impossible (favori, dossier) : l'écran est
/// revenu à l'état d'avant.
const notSavedMessage = 'Pas enregistré : vérifie ta connexion et réessaie.';

/// Régime et allergies illisibles (ni serveur, ni copie de l'appareil) : à ne
/// pas confondre avec « Aucune préférence ».
const preferencesUnavailableMessage =
    'Préférences indisponibles pour le moment';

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
  return _allergenLabels[key] ?? capitalizeFirst(key);
}

/// Occasions des données (sans accents) et leur libellé affiché.
const Map<String, String> _occasionLabels = {
  'noel': 'Noël',
  'ete': 'Été',
  'paques': 'Pâques',
};

/// Élément d'une liste des données (allergène, ustensile, occasion, type),
/// accents rétablis (« fruits a coque » → « Fruits à coque »).
String tagDisplayLabel(String raw) {
  final key = raw.trim().toLowerCase();
  return _allergenLabels[key] ??
      _occasionLabels[key] ??
      _typeLabels[key] ??
      capitalizeFirst(raw.trim());
}

/// « 1 recette », « 2 recettes ».
String countLabel(int count, String noun) =>
    '$count $noun${count > 1 ? 's' : ''}';

/// « la photo, le titre et la durée ».
String joinFrench(List<String> items) => items.length < 2
    ? items.join()
    : '${items.sublist(0, items.length - 1).join(', ')} et ${items.last}';

/// « 4,5 » : moyenne des notes à la française.
String formatRating(double value) =>
    value.toStringAsFixed(1).replaceAll('.', ',');
