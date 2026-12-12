import 'package:flutter/material.dart';

import '../../services/carbon_calculator.dart';
import '../../services/goal_fit.dart';
import '../../services/nutrition_calculator.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_pill.dart';
import 'score_card.dart';

/// « Pour ton objectif » : verdict et raisons, calculés pour la personne qui
/// regarde, ou une invitation à choisir son objectif.
class GoalFitCard extends StatelessWidget {
  const GoalFitCard({
    super.key,
    required this.goal,
    required this.onChoose,
    this.nutrition,
    this.portions,
    this.carbon,
    this.inSeason = false,
  });

  /// `null` si la personne n'en a pas encore choisi.
  final UserGoal? goal;
  final VoidCallback onChoose;
  final RecipeNutrition? nutrition;
  final int? portions;
  final RecipeCarbon? carbon;
  final bool inSeason;

  static const _icon =
      Icon(Icons.flag_outlined, color: AppColors.green, size: AppSizes.icon);

  @override
  Widget build(BuildContext context) {
    final goal = this.goal;
    return AppCard(child: goal == null ? _invitation() : _verdict(goal));
  }

  Widget _invitation() {
    return Row(children: [
      _icon,
      const SizedBox(width: AppSpacing.m),
      Expanded(
        child: Text(
          'Choisis ton objectif pour savoir si cette recette te convient.',
          style: AppTextStyles.body,
        ),
      ),
      AppButton.quiet(label: 'Choisir', onPressed: onChoose),
    ]);
  }

  Widget _verdict(UserGoal goal) {
    final fit = evaluateGoalFit(
      goal,
      nutrition: nutrition,
      portions: portions,
      carbon: carbon,
      inSeason: inSeason,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.s,
      children: [
        Row(children: [
          _icon,
          const SizedBox(width: AppSpacing.m),
          Expanded(
            child: ScoreCardTitle(
                title: 'Pour ton objectif', subtitle: goal.label),
          ),
          AppIconButton(
            icon: Icons.edit_outlined,
            tooltip: "Changer d'objectif",
            onPressed: onChoose,
          ),
        ]),
        if (fit == null)
          Text('Pas assez d\'ingrédients reconnus pour en juger.',
              style: AppTextStyles.body)
        else ...[
          _level(fit.level),
          for (final reason in fit.reasons) _reason(reason),
          if (fit.reasons.isEmpty)
            Text('Ni particulièrement adaptée, ni à éviter pour cet objectif.',
                style: AppTextStyles.body),
          if (nutrition case final nutrition?
              when goal != UserGoal.reduceCarbon)
            Text(_landmarks(nutrition), style: AppTextStyles.detail),
        ],
        Text(
          'Indication calculée à partir des ingrédients, pas un conseil '
          'médical. Pour un suivi adapté à ta santé, parles-en à un médecin '
          'ou à un diététicien.',
          style: AppTextStyles.detail,
        ),
      ],
    );
  }

  Widget _level(GoalFitLevel level) => switch (level) {
        GoalFitLevel.good => AppPill(label: level.label),
        GoalFitLevel.fair => AppPill.neutral(label: level.label),
        GoalFitLevel.poor => AppPill.orange(label: level.label),
      };

  Widget _reason(GoalReason reason) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          reason.positive
              ? Icons.check_circle_outline
              : Icons.remove_circle_outline,
          size: AppSizes.smallIcon,
          color: reason.positive ? AppColors.green : AppColors.heart,
        ),
        const SizedBox(width: AppSpacing.s),
        Expanded(child: Text(reason.text, style: AppTextStyles.body)),
      ],
    );
  }

  /// « 185 kcal et 6 g de protéines pour 100 g ; 450 kcal par portion. »
  String _landmarks(RecipeNutrition n) {
    final f = n.per100g;
    final portions = this.portions;
    final portion =
        portions != null && portions > 0 ? n.perPortion(portions) : null;
    return 'Repères : ${f.kcal.round()} kcal et ${f.proteins.round()} g de '
        'protéines pour 100 g'
        '${portion == null ? '' : ' ; ${portion.kcal.round()} kcal et '
            '${portion.proteins.round()} g de protéines par portion'}.';
  }
}
