import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';

/// Haut de la page, toujours visible : bouton pour partir et titre du quiz.
class QuizHeader extends StatelessWidget {
  const QuizHeader({super.key, required this.title, this.leave});

  final String title;

  /// `null` s'il n'y a pas de page derrière.
  final AppIconButton? leave;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: AppSizes.touchTarget, child: leave),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title,
                textAlign: TextAlign.center, style: AppTextStyles.sectionTitle),
          ),
        ),
        // Autant de place qu'à gauche : le titre reste au milieu.
        const SizedBox(width: AppSizes.touchTarget),
      ],
    );
  }
}

/// Barre de progression. [number] commence à 1.
class QuizProgress extends StatelessWidget {
  const QuizProgress({super.key, required this.number, required this.total});

  final int number;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Progression : question $number sur $total',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: AppRadius.bar,
        child: LinearProgressIndicator(
          value: number / total,
          minHeight: AppSizes.bar,
          color: AppColors.green,
          backgroundColor: AppColors.beigeBorder,
        ),
      ),
    );
  }
}

/// Ce qu'une réponse montre : rien avant d'avoir répondu, ni sur les réponses
/// fausses qu'on n'a pas choisies.
enum AnswerMark { none, right, wrong }

/// Réponse possible : sa lettre, son texte et, une fois la question jouée, si
/// elle est bonne ou mauvaise.
class QuizAnswerCard extends StatelessWidget {
  const QuizAnswerCard({
    super.key,
    required this.index,
    required this.text,
    required this.mark,
    required this.isPlayable,
    required this.onTap,
  });

  final int index;
  final String text;
  final AnswerMark mark;

  /// Faux une fois la question jouée : ce n'est plus un bouton.
  final bool isPlayable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (background, accent, icon, verdict) = switch (mark) {
      AnswerMark.none => (Colors.white, null, null, ''),
      AnswerMark.right => (
          AppColors.greenTint,
          AppColors.green,
          Icons.check_circle_rounded,
          ', bonne réponse'
        ),
      AnswerMark.wrong => (
          AppColors.redTint,
          AppColors.error,
          Icons.cancel_rounded,
          ', mauvaise réponse'
        ),
    };
    return Semantics(
      label: '$text$verdict',
      button: isPlayable,
      child: DecoratedBox(
        decoration: const BoxDecoration(
            borderRadius: AppRadius.card, boxShadow: AppShadows.card),
        child: Material(
          color: background,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.card,
            side: accent == null
                ? BorderSide.none
                : BorderSide(color: accent, width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            // Question jouée : rien ne bouge sous le doigt, mais la carte garde
            // le focus du clavier.
            onTap: onTap,
            hoverColor: isPlayable ? null : Colors.transparent,
            highlightColor: isPlayable ? null : Colors.transparent,
            splashColor: isPlayable ? null : Colors.transparent,
            // La réponse est déjà dans l'annonce ci-dessus.
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.l),
                child: Row(
                  children: [
                    _letter(accent),
                    const SizedBox(width: AppSpacing.m),
                    Expanded(child: Text(text, style: AppTextStyles.body)),
                    if (icon != null) ...[
                      const SizedBox(width: AppSpacing.s),
                      Icon(icon, size: AppSizes.icon, color: accent),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// A, B, C, D… dans un rond.
  Widget _letter(Color? accent) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s),
      decoration: BoxDecoration(
          color: accent ?? AppColors.greenTint, shape: BoxShape.circle),
      child: SizedBox(
        width: AppSpacing.l,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            String.fromCharCode(65 + index),
            style: AppTextStyles.label.copyWith(
                color: accent == null ? AppColors.green : Colors.white),
          ),
        ),
      ),
    );
  }
}

/// Explication, une fois la question jouée.
class QuizExplanation extends StatelessWidget {
  const QuizExplanation({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lightbulb_outline_rounded,
              size: AppSizes.icon, color: AppColors.green),
          const SizedBox(width: AppSpacing.m),
          Expanded(child: Text(text, style: AppTextStyles.body)),
        ],
      ),
    );
  }
}

/// Fin de la partie : mot d'encouragement, score, puis recommencer ou partir.
class QuizResult extends StatelessWidget {
  const QuizResult({
    super.key,
    required this.score,
    required this.total,
    required this.onRestart,
    required this.onLeave,
  });

  final int score;
  final int total;
  final VoidCallback onRestart;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final percentage = (score / total * 100).round();
    final (message, icon) = switch (percentage) {
      >= 80 => ('Excellent\u00a0!\u00a0🎉', Icons.emoji_events_rounded),
      >= 60 => ('Bien joué\u00a0!\u00a0👍', Icons.thumb_up_rounded),
      >= 40 => ('Pas mal\u00a0!\u00a0📚', Icons.school_rounded),
      _ => (
          'Continue d\'apprendre\u00a0!\u00a0💪',
          Icons.fitness_center_rounded
        ),
    };
    final (color, tint) = percentage >= 60
        ? (AppColors.green, AppColors.greenTint)
        : (AppColors.orangeText, AppColors.orangeTint);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xl),
            decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
            child: Icon(icon, size: AppSizes.largeIcon, color: color),
          ),
          const SizedBox(height: AppSpacing.l),
          Text(message,
              textAlign: TextAlign.center, style: AppTextStyles.largeTitle),
          const SizedBox(height: AppSpacing.l),
          Text('Ton score',
              textAlign: TextAlign.center, style: AppTextStyles.detail),
          Text('$score/$total',
              textAlign: TextAlign.center, style: AppTextStyles.pageTitle),
          Text('$percentage% de bonnes réponses',
              textAlign: TextAlign.center, style: AppTextStyles.detail),
          const SizedBox(height: AppSpacing.xl),
          AppButton.primary(label: 'Recommencer le quiz', onPressed: onRestart),
          const SizedBox(height: AppSpacing.m),
          AppButton.secondary(label: 'Retour à l\'accueil', onPressed: onLeave),
        ],
      ),
    );
  }
}
