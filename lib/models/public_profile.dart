/// Ce que tout le monde voit d'un compte : pseudo, bio, photo et compteurs.
class PublicProfile {
  const PublicProfile({
    required this.userId,
    required this.pseudo,
    this.bio = '',
    this.photo,
    this.followerCount = 0,
    this.followingCount = 0,
    this.recipeCount = 0,
    this.official = false,
  });

  factory PublicProfile.fromRow(Map<String, dynamic> row) {
    int count(String key) => (row[key] as num?)?.toInt() ?? 0;
    final photo = (row['photo'] as String?)?.trim();
    return PublicProfile(
      userId: row['user_id'] as String,
      pseudo: row['pseudo'] as String,
      bio: (row['bio'] as String?) ?? '',
      photo: photo == null || photo.isEmpty ? null : photo,
      followerCount: count('nb_abonnes'),
      followingCount: count('nb_abonnements'),
      recipeCount: count('nb_recettes'),
      official: row['officiel'] == true,
    );
  }

  final String userId;
  final String pseudo;
  final String bio;

  /// Chemin dans le bucket `recettes`, ou `null` sans photo.
  final String? photo;
  final int followerCount;
  final int followingCount;
  final int recipeCount;

  /// Compte officiel d'EcoDiet (il publie le catalogue d'origine).
  final bool official;
}
