/// Motifs de signalement acceptés par `signaler_commentaire()`.
enum ReportReason {
  spam('spam', 'Spam ou publicité'),
  hurtful('propos_blessants', 'Propos blessants'),
  offTopic('hors_sujet', 'Hors sujet'),
  other('autre', 'Autre');

  const ReportReason(this.code, this.label);
  final String code;
  final String label;
}

/// Moyenne et compteurs d'une recette (table `recette_stats`).
class RatingSummary {
  const RatingSummary({
    this.ratingCount = 0,
    this.ratingSum = 0,
    this.commentCount = 0,
  });

  factory RatingSummary.fromRow(Map<String, dynamic>? row) {
    int count(String key) => (row?[key] as num?)?.toInt() ?? 0;
    return RatingSummary(
      ratingCount: count('nb_notes'),
      ratingSum: count('somme_notes'),
      commentCount: count('nb_commentaires'),
    );
  }

  final int ratingCount;
  final int ratingSum;
  final int commentCount;

  /// Après le passage d'une note de [before] à [after] (`null` : aucune),
  /// quand la base ne peut pas être relue.
  RatingSummary withRating({required int? before, required int? after}) =>
      RatingSummary(
        ratingCount:
            ratingCount + (after == null ? 0 : 1) - (before == null ? 0 : 1),
        ratingSum: ratingSum + (after ?? 0) - (before ?? 0),
        commentCount: commentCount,
      );

  /// Moyenne arrondie au dixième, comme dans les vues ; `null` sans note.
  double? get average =>
      ratingCount == 0 ? null : (ratingSum * 10 / ratingCount).round() / 10;
}

/// Un commentaire, avec le pseudo et la photo de son auteur.
class RecipeComment {
  const RecipeComment({
    required this.id,
    required this.recipeId,
    required this.authorId,
    required this.authorPseudo,
    required this.text,
    required this.createdAt,
    this.authorPhoto,
    this.hidden = false,
  });

  factory RecipeComment.fromRow(Map<String, dynamic> row) {
    final profile = row['profils'] is Map
        ? Map<String, dynamic>.from(row['profils'] as Map)
        : const <String, dynamic>{};
    final photo = (profile['photo'] as String?)?.trim();
    return RecipeComment(
      id: (row['commentaire_id'] as num).toInt(),
      recipeId: row['recette_id'] as String,
      authorId: row['auteur_id'] as String,
      authorPseudo: (profile['pseudo'] as String?) ?? '',
      authorPhoto: photo == null || photo.isEmpty ? null : photo,
      text: (row['texte'] as String?) ?? '',
      createdAt: DateTime.tryParse('${row['cree_le']}')?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      hidden: row['masque'] == true,
    );
  }

  final int id;
  final String recipeId;
  final String authorId;
  final String authorPseudo;
  final String? authorPhoto;
  final String text;
  final DateTime createdAt;

  /// Masqué après trois signalements : seul son auteur le voit encore.
  final bool hidden;
}
