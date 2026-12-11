part of '../ecodiet_api.dart';

// Quiz.
mixin _QuizApi on _ApiCore {
  // ============================================================================
  // QUIZ
  // ============================================================================

  // Quiz : contenu public lu dans Supabase (tables quiz, quiz_question,
  // quiz_option) ; scores enregistrés dans user_quiz_score pour la personne
  // connectée. Sans Supabase, pas de quiz (comme avant).

  Future<List<Quiz>> getAllQuizzes() async {
    if (!usesSupabaseCatalog) return [];
    try {
      final rows = await _supabaseCatalog!.quizRows();
      return (rows ?? const []).map(Quiz.fromMap).toList();
    } catch (error, stack) {
      _logIgnored('getAllQuizzes', error, stack);
      return [];
    }
  }

  Future<Quiz?> getQuizById(int quizId) async {
    if (!usesSupabaseCatalog) return null;
    try {
      final row = await _supabaseCatalog!.quizRow(quizId);
      return row == null ? null : Quiz.fromMap(row);
    } catch (error, stack) {
      _logIgnored('getQuizById', error, stack);
      return null;
    }
  }

  /// Questions du quiz. Erreur si Supabase ne répond pas : la page du quiz
  /// l'affiche au lieu d'un quiz vide.
  Future<List<QuizQuestion>> getQuizQuestions(int quizId) async {
    if (!usesSupabaseCatalog) return [];
    final rows = await _supabaseCatalog!.quizQuestionRows(quizId);
    if (rows == null) throw Exception('Quiz indisponible pour le moment.');
    return [
      for (final row in rows)
        QuizQuestion.fromMap(row)..options = _quizOptions(row['quiz_option']),
    ];
  }

  /// Réponses d'une question, dans leur ordre d'affichage.
  List<QuizOption> _quizOptions(dynamic raw) {
    final options = [
      for (final option in (raw is List ? raw : const <dynamic>[])
          .whereType<Map<dynamic, dynamic>>())
        QuizOption.fromMap(Map<String, dynamic>.from(option)),
    ];
    options.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    return options;
  }

  /// Enregistre le score d'un quiz terminé. Faux sans connexion Supabase.
  Future<bool> saveQuizScore(int quizId, int score, int totalQuestions) async {
    if (!usesSupabaseAccounts || _currentUser == null) return false;
    try {
      await _supabaseAccount!.saveQuizScore(quizId, score, totalQuestions);
      return true;
    } catch (error, stack) {
      _logIgnored('saveQuizScore', error, stack);
      return false;
    }
  }
}
