// Modèles de quiz lus dans Supabase (tables quiz, quiz_question et
// quiz_option). Le score est seulement enregistré (saveQuizScore).

import 'package:flutter/material.dart';

/// Modèle représentant un quiz
class Quiz {
  final int? quizId;
  final String title;
  final String? description;
  final String? imageUrl;
  final int difficulty;

  Quiz({
    this.quizId,
    required this.title,
    this.description,
    this.imageUrl,
    this.difficulty = 1,
  });

  factory Quiz.fromMap(Map<String, dynamic> map) {
    return Quiz(
      quizId: map['quiz_id'] as int?,
      title: map['title'] as String,
      description: map['description'] as String?,
      imageUrl: map['image_url'] as String?,
      difficulty: map['difficulty'] as int? ?? 1,
    );
  }
}

/// Modèle représentant une question de quiz
class QuizQuestion {
  final int? questionId;
  final int quizId;
  final String questionText;
  final String? explanation;
  final int orderIndex;
  List<QuizOption> options;

  QuizQuestion({
    this.questionId,
    required this.quizId,
    required this.questionText,
    this.explanation,
    this.orderIndex = 0,
    this.options = const [],
  });

  factory QuizQuestion.fromMap(Map<String, dynamic> map) {
    return QuizQuestion(
      questionId: map['question_id'] as int?,
      quizId: map['quiz_id'] as int,
      questionText: map['question_text'] as String,
      explanation: map['explanation'] as String?,
      orderIndex: map['order_index'] as int? ?? 0,
    );
  }

  int? get correctAnswerIndex {
    for (int i = 0; i < options.length; i++) {
      if (options[i].isCorrect) return i;
    }
    return null;
  }
}

/// Modèle représentant une option de réponse
class QuizOption {
  final int? optionId;
  final int questionId;
  final String optionText;
  final bool isCorrect;
  final int orderIndex;

  QuizOption({
    this.optionId,
    required this.questionId,
    required this.optionText,
    this.isCorrect = false,
    this.orderIndex = 0,
  });

  factory QuizOption.fromMap(Map<String, dynamic> map) {
    final rawIsCorrect = map['is_correct'];
    return QuizOption(
      optionId: map['option_id'] as int?,
      questionId: map['question_id'] as int,
      optionText: map['option_text'] as String,
      isCorrect: rawIsCorrect == true || rawIsCorrect == 1,
      orderIndex: map['order_index'] as int? ?? 0,
    );
  }
}

/// Quiz tel que la carte de l'accueil l'affiche (avec icône).
class QuizPreview {
  final String id;
  final String title;
  final String description;
  final String? imageUrl;
  final IconData icon;

  QuizPreview({
    required this.id,
    required this.title,
    required this.description,
    this.imageUrl,
    this.icon = Icons.quiz_outlined,
  });
}
