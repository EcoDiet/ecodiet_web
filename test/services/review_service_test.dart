import 'dart:io';

import 'package:eco_diet_v0/models/review.dart';
import 'package:eco_diet_v0/services/review_service.dart';
import 'package:eco_diet_v0/utils/relative_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
