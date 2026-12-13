import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/quiz.dart';
import '../../services/ecodiet_api.dart';
import '../../utils/app_log.dart';

/// Question telle que l'écran l'affiche, avec la place de la bonne réponse.
class DisplayedQuestion {
  const DisplayedQuestion({
    required this.question,
    required this.options,
    required this.correctAnswerIndex,
    this.explanation,
  });

  final String question;
  final List<String> options;
  final int correctAnswerIndex;
  final String? explanation;
}

/// Partie de quiz : lecture des questions, réponses, score et son envoi.
/// L'API est injectable pour les tests.
class QuizController extends ChangeNotifier {
  QuizController({required String? id, EcoDietApi? api})
      : _quizId = id == null ? null : int.tryParse(id),
        _api = api ?? EcoDietApi();

  /// `null` si l'adresse de la page n'en donne pas de valable : il n'y a alors
  /// rien à lire.
  final int? _quizId;
  final EcoDietApi _api;
  bool _disposed = false;

  Quiz? _quiz;
  List<DisplayedQuestion> _questions = const [];
  late bool _isLoading = _quizId != null;
  bool _loadFailed = false;
  int _currentQuestionIndex = 0;
  int? _selectedAnswerIndex;
  int _score = 0;
  bool _isCompleted = false;

  /// Questions jouables ; vide avant la lecture, ou s'il n'y a rien à jouer.
  List<DisplayedQuestion> get questions => _questions;
  bool get isLoading => _isLoading;

  /// Vrai si les questions n'ont pas pu être lues.
  bool get loadFailed => _loadFailed;

  int get currentQuestionIndex => _currentQuestionIndex;

  /// À lire seulement si [questions] n'est pas vide.
  DisplayedQuestion get currentQuestion => _questions[_currentQuestionIndex];
  bool get isLastQuestion => _currentQuestionIndex >= _questions.length - 1;

  /// Réponse choisie à la question en cours, ou `null`.
  int? get selectedAnswerIndex => _selectedAnswerIndex;
  bool get hasAnswered => _selectedAnswerIndex != null;

  /// Nombre de bonnes réponses.
  int get score => _score;

  /// La partie est finie : place aux résultats.
  bool get isCompleted => _isCompleted;

  /// Lit le quiz puis ses questions, au premier affichage.
  Future<void> load() async {
    final quizId = _quizId;
    if (quizId == null) return;
    try {
      final quiz = await _api.getQuizById(quizId);
      final questions = await _api.getQuizQuestions(quizId);
      if (_disposed) return;
      _quiz = quiz;
      // Une question sans bonne réponse valable est écartée, plutôt que de
      // désigner la première option par défaut.
      _questions = [
        for (final q in questions)
          if (q.correctAnswerIndex case final correct?)
            DisplayedQuestion(
              question: q.questionText,
              options: q.options.map((o) => o.optionText).toList(),
              correctAnswerIndex: correct,
              explanation: q.explanation,
            ),
      ];
    } catch (error, stack) {
      appLog.w('Erreur chargement quiz $quizId',
          error: error, stackTrace: stack);
      if (_disposed) return;
      _loadFailed = true;
    }
    _isLoading = false;
    notifyListeners();
  }

  /// Choisit une réponse. La première compte, les suivantes sont ignorées.
  void selectAnswer(int index) {
    if (hasAnswered || _questions.isEmpty) return;
    _selectedAnswerIndex = index;
    if (index == currentQuestion.correctAnswerIndex) _score++;
    notifyListeners();
  }

  /// Passe à la question suivante. Après la dernière, envoie le score et
  /// termine la partie, sans attendre la réponse du serveur.
  void nextQuestion() {
    if (isLastQuestion) {
      unawaited(_saveScore());
      _isCompleted = true;
    } else {
      _currentQuestionIndex++;
      _selectedAnswerIndex = null;
    }
    notifyListeners();
  }

  /// Nouvelle partie avec les mêmes questions, sans les relire.
  void restart() {
    _currentQuestionIndex = 0;
    _selectedAnswerIndex = null;
    _score = 0;
    _isCompleted = false;
    notifyListeners();
  }

  /// Sans les informations du quiz, le score n'est pas envoyé. Un refus n'est
  /// pas signalé ; le service en garde une trace.
  Future<void> _saveScore() async {
    final quizId = _quiz?.quizId;
    if (quizId == null) return;
    await _api.saveQuizScore(quizId, _score, _questions.length);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
