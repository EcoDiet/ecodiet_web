import 'dart:io';

import 'package:eco_diet_v0/pages/recipe_infos/reviews_section.dart'
    show formatRating;
import 'package:eco_diet_v0/services/review_service.dart';
import 'package:eco_diet_v0/utils/relative_date.dart';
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

  test('relativeDate', () {
    final now = DateTime(2026, 12, 9, 12);
    expect(relativeDate(now.subtract(const Duration(seconds: 20)), now: now),
        "à l'instant");
    expect(relativeDate(now.subtract(const Duration(minutes: 5)), now: now),
        'il y a 5 min');
    expect(relativeDate(now.subtract(const Duration(hours: 3)), now: now),
        'il y a 3 h');
    expect(relativeDate(now.subtract(const Duration(days: 2)), now: now),
        'il y a 2 j');
    expect(relativeDate(DateTime(2026, 11, 3), now: now), '03/11/2026');
  });

  test('motifs et longueur identiques à la base', () {
    final sql =
        File('supabase/migrations/20261209200000_notes_commentaires.sql')
            .readAsStringSync();
    final codes = ReportReason.values.map((r) => "'${r.code}'").join(', ');
    // Liste vérifiée par la table et par signaler_commentaire().
    expect(RegExp(RegExp.escape('in ($codes)')).allMatches(sql).length, 2);
    expect(sql, contains('char_length(texte) between 1 and $maxCommentLength'));
  });
}
