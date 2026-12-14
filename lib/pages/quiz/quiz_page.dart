import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/responsive.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/app_empty_state.dart';
import 'quiz_controller.dart';
import 'quiz_widgets.dart';

class QuizPage extends StatefulWidget {
  final String? id;
  final String? title;

  /// Injectable pour les tests ; il porte alors son propre identifiant.
  final QuizController? controller;

  const QuizPage({
    super.key,
    this.id,
    this.title,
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

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AppDialog(
        title: 'Quitter le quiz\u00a0?',
        content:
            const Text('Ta progression sera perdue si tu quittes maintenant.'),
        actions: [
          AppButton.quiet(
              label: 'Continuer', onPressed: () => Navigator.pop(context)),
          AppButton.danger(
              label: 'Quitter', onPressed: () => Navigator.pop(context, true)),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.beige,
      body: SafeArea(child: _content()),
    );
  }

  Widget _content() {
    if (_c.isLoading) return const Center(child: CircularProgressIndicator());
    if (_c.questions.isEmpty) return _nothingToPlay();
    if (_c.isCompleted) return _result();
    return _game();
  }

  /// Marge de chaque côté de la page.
  double get _side => isDesktop(context) ? AppSpacing.xxl : AppSpacing.l;

  /// Colonne au milieu de l'écran, jamais trop large.
  Widget _column(List<Widget> children) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(children: children),
      ),
    );
  }

  Widget _header(AppIconButton? leave) {
    return Padding(
      // Le bouton a déjà sa marge : son icône s'aligne sur le contenu.
      padding: EdgeInsets.symmetric(
          horizontal: _side - AppSpacing.s, vertical: AppSpacing.s),
      child: QuizHeader(title: widget.title ?? 'Quiz', leave: leave),
    );
  }

  Widget _nothingToPlay() {
    return _column([
      _header(Navigator.canPop(context)
          ? AppIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Retour',
              color: AppColors.green,
              onPressed: () => Navigator.pop(context))
          : null),
      Expanded(
        child: SingleChildScrollView(
          padding:
              EdgeInsets.symmetric(horizontal: _side, vertical: AppSpacing.l),
          child: _c.loadFailed
              ? const AppEmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: 'Le quiz n\'a pas pu être chargé.',
                  message: 'Réessaie dans quelques instants.')
              : const AppEmptyState(
                  icon: Icons.quiz_outlined,
                  title: 'Aucune question disponible'),
        ),
      ),
    ]);
  }

  Widget _result() {
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(_side),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.dialogWidth),
          child: QuizResult(
            score: _c.score,
            total: _c.questions.length,
            onRestart: _c.restart,
            onLeave: () => Navigator.pop(context),
          ),
        ),
      ),
    );
  }

  Widget _game() {
    final question = _c.currentQuestion;
    final number = _c.currentQuestionIndex + 1;
    final total = _c.questions.length;
    return _column([
      _header(AppIconButton(
          icon: Icons.close_rounded,
          tooltip: 'Quitter le quiz',
          color: AppColors.green,
          onPressed: _confirmLeave)),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: _side),
        child: QuizProgress(number: number, total: total),
      ),
      Expanded(
        child: SingleChildScrollView(
          // Une clé par question : la suivante s'ouvre en haut, même si on a
          // défilé pour lire l'explication.
          key: ValueKey(_c.currentQuestionIndex),
          padding:
              EdgeInsets.symmetric(horizontal: _side, vertical: AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Question $number/$total',
                  semanticsLabel: 'Question $number sur $total',
                  style: AppTextStyles.detail),
              const SizedBox(height: AppSpacing.xs),
              // Espace insécable : le « ? » ne passe jamais seul à la ligne.
              Text(question.question.replaceAll(' ?', '\u00a0?'),
                  style: AppTextStyles.largeTitle),
              const SizedBox(height: AppSpacing.xl),
              ..._answers(question),
              if (question.explanation case final explanation?
                  when _c.hasAnswered) ...[
                const SizedBox(height: AppSpacing.m),
                QuizExplanation(text: explanation),
              ],
            ],
          ),
        ),
      ),
      if (_c.hasAnswered)
        Padding(
          padding:
              EdgeInsets.symmetric(horizontal: _side, vertical: AppSpacing.l),
          child: SizedBox(
            width: isDesktop(context) ? 300 : double.infinity,
            child: AppButton.primary(
              label: _c.isLastQuestion
                  ? 'Voir les résultats'
                  : 'Question suivante',
              onPressed: _c.nextQuestion,
            ),
          ),
        ),
    ]);
  }

  /// Les réponses, une par ligne ; deux sur un grand écran, de même hauteur.
  List<Widget> _answers(DisplayedQuestion question) {
    final perRow = isDesktop(context) ? 2 : 1;
    final count = question.options.length;
    return [
      for (var first = 0; first < count; first += perRow) ...[
        if (first > 0) const SizedBox(height: AppSpacing.m),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = first; i < first + perRow; i++) ...[
                if (i > first) const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: i < count
                      ? QuizAnswerCard(
                          index: i,
                          text: question.options[i],
                          mark: _mark(i, question),
                          isPlayable: !_c.hasAnswered,
                          onTap: () => _c.selectAnswer(i),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      ],
    ];
  }

  AnswerMark _mark(int index, DisplayedQuestion question) {
    if (!_c.hasAnswered) return AnswerMark.none;
    if (index == question.correctAnswerIndex) return AnswerMark.right;
    if (index == _c.selectedAnswerIndex) return AnswerMark.wrong;
    return AnswerMark.none;
  }
}
