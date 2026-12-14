import 'dart:io';

import 'package:eco_diet_v0/models/review.dart';
import 'package:eco_diet_v0/services/review_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
