const String kMarmitonImageBaseUrl = 'https://assets.afcdn.com/recipe/';

/// Adresse de base des photos de recettes : le bucket `recettes` de Supabase
/// (voir `EcoDietApi.configureSupabase`) ; vide sans Supabase.
String recipeImageBaseUrl = '';

/// Retourne l'URL complète d'une image recette à partir du nom de fichier stocké en BDD.
String recipeImageUrl(String photo) {
  if (photo.isEmpty) return '';
  if (photo.startsWith('http')) return photo;
  if (photo.toLowerCase().endsWith('.jpg') ||
      photo.toLowerCase().endsWith('.jpeg') ||
      photo.toLowerCase().endsWith('.png') ||
      photo.toLowerCase().endsWith('.webp')) {
    if (recipeImageBaseUrl.isEmpty) return '';
    return '$recipeImageBaseUrl$photo';
  }
  return '$kMarmitonImageBaseUrl$photo';
}
