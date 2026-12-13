import 'package:flutter/material.dart';
import '../../utils/responsive.dart';
import '../../utils/app_colors.dart';
import 'quiz_controller.dart';

class QuizPage extends StatefulWidget {
  final String? id;
  final String? title;
  final String? description;

  /// Injectable pour les tests ; il porte alors son propre identifiant.
  final QuizController? controller;

  const QuizPage({
    super.key,
    this.id,
    this.title,
    this.description,
    this.controller,
  });

  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  late final QuizController _c =
      widget.controller ?? QuizController(id: widget.id);

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChanged);
    _c.load();
  }

  @override
  void dispose() {
    _c.removeListener(_onChanged);
    if (widget.controller == null) _c.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Color _getOptionColor(int index) {
    if (!_c.hasAnswered) {
      return _c.selectedAnswerIndex == index
          ? AppColors.green.withValues(alpha: 0.1)
          : Colors.white;
    }

    if (index == _c.currentQuestion.correctAnswerIndex) {
      return Colors.green.withValues(alpha: 0.2);
    }

    if (index == _c.selectedAnswerIndex) {
      return Colors.red.withValues(alpha: 0.2);
    }

    return Colors.white;
  }

  Color _getOptionBorderColor(int index) {
    if (!_c.hasAnswered) {
      return _c.selectedAnswerIndex == index
          ? AppColors.green
          : Colors.grey.shade300;
    }

    if (index == _c.currentQuestion.correctAnswerIndex) {
      return AppColors.green;
    }

    if (index == _c.selectedAnswerIndex) {
      return Colors.red;
    }

    return Colors.grey.shade300;
  }

  IconData? _getOptionIcon(int index) {
    if (!_c.hasAnswered) return null;

    if (index == _c.currentQuestion.correctAnswerIndex) {
      return Icons.check_circle;
    }

    if (index == _c.selectedAnswerIndex &&
        index != _c.currentQuestion.correctAnswerIndex) {
      return Icons.cancel;
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (_c.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_c.questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: Text(widget.title ?? 'Quiz'),
        ),
        body: Center(
          child: Text(_c.loadFailed
              ? 'Le quiz n\'a pas pu être chargé. Réessaie dans quelques instants.'
              : 'Aucune question disponible'),
        ),
      );
    }

    if (_c.isCompleted) {
      return _buildResultScreen();
    }

    final desktop = isDesktop(context);
    final question = _c.currentQuestion;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              children: [
                // Header
                _buildHeader(),

                // Progress bar
                _buildProgressBar(),

                // Contenu
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: desktop ? 32 : 16,
                      vertical: 16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Numéro de question
                        Semantics(
                          label:
                              'Question ${_c.currentQuestionIndex + 1} sur ${_c.questions.length}',
                          child: Text(
                            'Question ${_c.currentQuestionIndex + 1}/${_c.questions.length}',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Question
                        Text(
                          question.question,
                          style: TextStyle(
                            fontSize: desktop ? 24 : 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.text,
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Options : grille 2 colonnes sur desktop
                        if (desktop)
                          GridView.count(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 4.5,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            children: question.options
                                .asMap()
                                .entries
                                .map((entry) =>
                                    _buildOptionCard(entry.key, entry.value))
                                .toList(),
                          )
                        else
                          ...question.options.asMap().entries.map((entry) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _buildOptionCard(entry.key, entry.value),
                            );
                          }),

                        // Explication (après réponse)
                        if (_c.hasAnswered && question.explanation != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppColors.green.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.green.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.lightbulb_outline,
                                  color: AppColors.green,
                                  size: 24,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    question.explanation!,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: AppColors.text,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // Bouton suivant
                if (_c.hasAnswered)
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: desktop ? 32 : 16,
                      vertical: 16,
                    ),
                    child: SizedBox(
                      width: desktop ? 300 : double.infinity,
                      child: ElevatedButton(
                        onPressed: _c.nextQuestion,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25),
                          ),
                        ),
                        child: Text(
                          _c.isLastQuestion
                              ? 'Voir les résultats'
                              : 'Question suivante',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close, color: AppColors.text),
            tooltip: 'Quitter le quiz',
            onPressed: () => _showExitDialog(),
          ),
          Expanded(
            child: Text(
              widget.title ?? 'Quiz',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.text,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _buildProgressBar() {
    final progress = (_c.currentQuestionIndex + 1) / _c.questions.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Semantics(
            label:
                'Progression : question ${_c.currentQuestionIndex + 1} sur ${_c.questions.length}',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: Colors.grey[200],
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppColors.green),
                minHeight: 8,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildOptionCard(int index, String option) {
    final icon = _getOptionIcon(index);
    String semanticsLabel = option;
    if (_c.hasAnswered) {
      final isCorrect = index == _c.currentQuestion.correctAnswerIndex;
      final isSelected = index == _c.selectedAnswerIndex;
      if (isCorrect) {
        semanticsLabel += ', bonne réponse';
      } else if (isSelected) {
        semanticsLabel += ', mauvaise réponse';
      }
    }

    return Semantics(
      label: semanticsLabel,
      button: !_c.hasAnswered,
      child: InkWell(
        onTap: () => _c.selectAnswer(index),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _getOptionColor(index),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _getOptionBorderColor(index),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.orange.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    String.fromCharCode(65 + index), // A, B, C, D
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.orange,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  option,
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppColors.text,
                  ),
                ),
              ),
              if (icon != null)
                Icon(
                  icon,
                  color:
                      icon == Icons.check_circle ? AppColors.green : Colors.red,
                  size: 24,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultScreen() {
    final desktop = isDesktop(context);
    final percentage = (_c.score / _c.questions.length * 100).round();
    String message;
    Color messageColor;
    IconData messageIcon;

    if (percentage >= 80) {
      message = 'Excellent ! 🎉';
      messageColor = AppColors.lightGreen;
      messageIcon = Icons.emoji_events;
    } else if (percentage >= 60) {
      message = 'Bien joué ! 👍';
      messageColor = AppColors.green;
      messageIcon = Icons.thumb_up;
    } else if (percentage >= 40) {
      message = 'Pas mal ! 📚';
      messageColor = AppColors.orange;
      messageIcon = Icons.school;
    } else {
      message = 'Continue d\'apprendre ! 💪';
      messageColor = AppColors.orangeDark;
      messageIcon = Icons.fitness_center;
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Padding(
              padding: EdgeInsets.all(desktop ? 48 : 24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: messageColor.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      messageIcon,
                      size: desktop ? 80 : 64,
                      color: messageColor,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    message,
                    style: TextStyle(
                      fontSize: desktop ? 32 : 28,
                      fontWeight: FontWeight.bold,
                      color: messageColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Ton score',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[700],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_c.score}/${_c.questions.length}',
                    style: const TextStyle(
                      fontSize: 48,
                      fontWeight: FontWeight.bold,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$percentage% de bonnes réponses',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[700],
                    ),
                  ),
                  const SizedBox(height: 48),
                  if (desktop)
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _c.restart,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.green,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25),
                              ),
                            ),
                            child: const Text(
                              'Recommencer le quiz',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.green,
                              side: const BorderSide(color: AppColors.green),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25),
                              ),
                            ),
                            child: const Text(
                              'Retour à l\'accueil',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  else ...[
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _c.restart,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25),
                          ),
                        ),
                        child: const Text(
                          'Recommencer le quiz',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.green,
                          side: const BorderSide(color: AppColors.green),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25),
                          ),
                        ),
                        child: const Text(
                          'Retour à l\'accueil',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showExitDialog() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quitter le quiz\u00a0?'),
        content: const Text(
          'Ta progression sera perdue si tu quittes maintenant.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Continuer'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text(
              'Quitter',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }
}
