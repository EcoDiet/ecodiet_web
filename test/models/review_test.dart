import 'package:eco_diet_v0/models/review.dart';
import 'package:eco_diet_v0/utils/text_labels.dart' show formatRating;
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RatingSummary', () {
    test('moyenne arrondie au dixième, comme les vues', () {
      final s = RatingSummary.fromRow(
          {'nb_notes': 3, 'somme_notes': 13, 'nb_commentaires': 2});
      expect(s.ratingCount, 3);
      expect(s.average, 4.3);
      expect(s.commentCount, 2);
      expect(formatRating(s.average!), '4,3');
    });

    test('sans ligne ni note : pas de moyenne', () {
      final s = RatingSummary.fromRow(null);
      expect(s.ratingCount, 0);
      expect(s.average, isNull);
    });
  });

  group('RecipeComment', () {
    test('lit le commentaire et le profil joint', () {
      final c = RecipeComment.fromRow({
        'commentaire_id': 12,
        'recette_id': 'u1',
        'auteur_id': 'abc',
        'texte': 'Très bon',
        'cree_le': '2026-12-09T10:00:00+00:00',
        'masque': false,
        'profils': {'pseudo': 'chef', 'photo': ' '},
      });
      expect(c.id, 12);
      expect(c.authorPseudo, 'chef');
      expect(c.authorPhoto, isNull);
      expect(c.hidden, isFalse);
      expect(c.createdAt.toUtc(), DateTime.utc(2026, 12, 9, 10));
    });

    test('commentaire masqué, profil absent', () {
      final c = RecipeComment.fromRow({
        'commentaire_id': 3,
        'recette_id': 'u1',
        'auteur_id': 'abc',
        'texte': 'x',
        'cree_le': '2026-12-09T10:00:00Z',
        'masque': true,
        'profils': null,
      });
      expect(c.hidden, isTrue);
      expect(c.authorPseudo, '');
    });
  });
}
