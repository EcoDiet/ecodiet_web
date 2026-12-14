import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/review.dart';
import '../utils/app_log.dart';
import 'supabase_client_x.dart';

/// Même limite que la base (migration 20261209200000).
const maxCommentLength = 1000;

/// Échec d'une note, d'un commentaire ou d'un signalement, avec un message
/// prêt à afficher.
class ReviewException implements Exception {
  const ReviewException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Notes, commentaires et signalements des recettes.
///
/// La lecture marche sans compte ; noter, commenter et signaler demandent une
/// personne connectée (et un pseudo pour commenter). Les règles sont dans la
/// base : chaque fonction renvoie un message écrit pour être affiché.
class ReviewService {
  ReviewService(this._client);

  final SupabaseClient _client;

  /// Change à chaque note ou commentaire : les cartes qui affichent la
  /// moyenne l'écoutent pour se recharger.
  static final changes = ValueNotifier<int>(0);

  static const _commentColumns =
      'commentaire_id, recette_id, auteur_id, texte, cree_le, masque, '
      'profils(pseudo, photo)';

  String? get userId => _client.signedInUserId;

  Future<RatingSummary> summary(String recipeId) async {
    try {
      final row = await _client
          .from('recette_stats')
          .select('nb_notes, somme_notes, nb_commentaires')
          .eq('recette_id', recipeId)
          .maybeSingle();
      return RatingSummary.fromRow(row);
    } catch (error, stack) {
      appLog.w('Note moyenne non lue', error: error, stackTrace: stack);
      throw const ReviewException('Avis indisponibles : vérifie ta connexion.');
    }
  }

  /// Note donnée par la personne connectée, ou `null`.
  Future<int?> myRating(String recipeId) async {
    final id = userId;
    if (id == null) return null;
    try {
      final row = await _client
          .from('notes_recette')
          .select('note')
          .eq('recette_id', recipeId)
          .eq('user_id', id)
          .maybeSingle();
      return (row?['note'] as num?)?.toInt();
    } catch (error, stack) {
      // Sans sa note, la fiche reste lisible ; la personne peut renoter.
      appLog.w('Note personnelle non lue', error: error, stackTrace: stack);
      return null;
    }
  }

  /// Donne une note de 1 à 5, ou retire la sienne avec `null`.
  Future<void> rate(String recipeId, int? rating) async {
    await _call(
        'Note impossible',
        () => _client.rpc('noter_recette',
            params: {'p_recette_id': recipeId, 'p_note': rating}));
    changes.value++;
  }

  /// Commentaires visibles, du plus récent au plus ancien.
  Future<List<RecipeComment>> comments(String recipeId,
      {int limit = 100}) async {
    try {
      final rows = await _client
          .from('commentaires')
          .select(_commentColumns)
          .eq('recette_id', recipeId)
          .order('cree_le', ascending: false)
          .limit(limit);
      return [for (final row in rows) RecipeComment.fromRow(row)];
    } catch (error, stack) {
      appLog.w('Commentaires non lus', error: error, stackTrace: stack);
      throw const ReviewException(
          'Commentaires indisponibles : vérifie ta connexion.');
    }
  }

  /// Publie un commentaire ; renvoie son identifiant.
  Future<int> addComment(String recipeId, String text) async {
    final id = await _call(
        'Commentaire impossible',
        () => _client.rpc('commenter',
            params: {'p_recette_id': recipeId, 'p_texte': text}));
    changes.value++;
    return (id as num).toInt();
  }

  /// Supprime un commentaire : le sien, ou un commentaire sur sa recette.
  Future<void> deleteComment(int commentId) async {
    final List<Map<String, dynamic>> deleted;
    try {
      deleted = await _client
          .from('commentaires')
          .delete()
          .eq('commentaire_id', commentId)
          .select('commentaire_id');
    } catch (error, stack) {
      appLog.w('Commentaire non supprimé', error: error, stackTrace: stack);
      throw const ReviewException(
          'Suppression impossible : vérifie ta connexion.');
    }
    if (deleted.isEmpty) {
      throw const ReviewException(
          'Tu ne peux supprimer que tes commentaires, ou ceux de tes recettes.');
    }
    changes.value++;
  }

  /// Parmi [commentIds], ceux que la personne connectée a déjà signalés.
  Future<Set<int>> myReports(Iterable<int> commentIds) async {
    final ids = commentIds.toList();
    if (userId == null || ids.isEmpty) return const {};
    try {
      final rows = await _client
          .from('signalements')
          .select('commentaire_id')
          .inFilter('commentaire_id', ids);
      return {for (final row in rows) (row['commentaire_id'] as num).toInt()};
    } catch (error, stack) {
      // Un commentaire déjà signalé paraît signalable : la base ne compte
      // pas deux fois la même personne.
      appLog.w('Signalements non lus', error: error, stackTrace: stack);
      return const {};
    }
  }

  Future<void> report(int commentId, ReportReason reason) => _call(
      'Signalement impossible',
      () => _client.rpc('signaler_commentaire',
          params: {'p_commentaire_id': commentId, 'p_motif': reason.code}));

  /// Appelle une fonction de la base ; ses messages d'erreur sont affichables.
  Future<dynamic> _call(String failure, Future<dynamic> Function() run) async {
    if (userId == null) {
      throw const ReviewException('Connecte-toi pour donner ton avis.');
    }
    try {
      return await run();
    } on PostgrestException catch (error, stack) {
      appLog.w('$failure : refus de la base', error: error, stackTrace: stack);
      throw ReviewException(
          const {'42501', '22023', '54000'}.contains(error.code)
              ? error.message
              : '$failure pour le moment.');
    } catch (error, stack) {
      appLog.w('$failure : pas de réponse', error: error, stackTrace: stack);
      throw ReviewException('$failure : vérifie ta connexion.');
    }
  }
}
