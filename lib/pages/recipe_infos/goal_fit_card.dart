import 'package:flutter/material.dart';

import '../../services/carbon_calculator.dart';
import '../../services/ecodiet_api.dart';
import '../../services/goal_fit.dart';
import '../../services/nutrition_calculator.dart';
import '../profile/goal_picker.dart';
import '../../utils/app_colors.dart';

const _green = AppColors.green;
const _dark = AppColors.text;

/// « Pour ton objectif » sur la fiche : verdict et raisons, calculés pour la
/// personne qui regarde. Rien sans compte Supabase.
class GoalFitCard extends StatefulWidget {
  const GoalFitCard({
    super.key,
    this.nutrition,
    this.portions,
    this.carbon,
    this.inSeason = false,
  });

  final RecipeNutrition? nutrition;
  final int? portions;
  final RecipeCarbon? carbon;
  final bool inSeason;

  @override
  State<GoalFitCard> createState() => _GoalFitCardState();
}

class _GoalFitCardState extends State<GoalFitCard> {
  @override
  void initState() {
    super.initState();
    // Fiche ouverte sans passer par l'accueil (lien direct) : on lit l'objectif.
    EcoDietApi().loadGoal();
  }

  @override
  Widget build(BuildContext context) {
    if (!EcoDietApi().canSetGoal) return const SizedBox.shrink();
    return ValueListenableBuilder<UserGoal?>(
      valueListenable: currentGoal,
      builder: (context, goal, _) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: goal == null ? _noGoal() : _verdict(goal),
      ),
    );
  }

  Widget _icon() => Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: _green.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.flag_outlined, color: _green, size: 24),
      );

  Widget _noGoal() {
    return Row(children: [
      _icon(),
      const SizedBox(width: 12),
      const Expanded(
        child: Text(
          'Choisis ton objectif pour savoir si cette recette te convient.',
          style: TextStyle(fontSize: 13, color: _dark),
        ),
      ),
      TextButton(
        onPressed: () => chooseGoal(context),
        child: const Text('Choisir'),
      ),
    ]);
  }

  Widget _verdict(UserGoal goal) {
    final fit = evaluateGoalFit(
      goal,
      nutrition: widget.nutrition,
      portions: widget.portions,
      carbon: widget.carbon,
      inSeason: widget.inSeason,
    );
    final level = fit?.level;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          _icon(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Pour ton objectif',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _dark)),
                Text(goal.label,
                    style: TextStyle(fontSize: 12, color: Colors.grey[700])),
              ],
            ),
          ),
          IconButton(
            tooltip: "Changer d'objectif",
            visualDensity: VisualDensity.compact,
            onPressed: () => chooseGoal(context),
            icon: Icon(Icons.edit_outlined, size: 18, color: Colors.grey[600]),
          ),
        ]),
        const SizedBox(height: 8),
        if (level != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: level.color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(level.label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: level.color)),
          ),
          const SizedBox(height: 8),
        ],
        if (fit == null)
          Text(
            'Pas assez d\'ingrédients reconnus pour en juger.',
            style: TextStyle(fontSize: 13, color: Colors.grey[700]),
          )
        else ...[
          for (final r in fit.reasons)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    r.positive
                        ? Icons.check_circle_outline
                        : Icons.remove_circle_outline,
                    size: 16,
                    color: r.positive ? _green : AppColors.orangeDark,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text(r.text,
                          style: const TextStyle(fontSize: 13, color: _dark))),
                ],
              ),
            ),
          if (fit.reasons.isEmpty)
            Text(
              'Ni particulièrement adaptée, ni à éviter pour cet objectif.',
              style: TextStyle(fontSize: 13, color: Colors.grey[700]),
            ),
          if (widget.nutrition != null && goal != UserGoal.reduceCarbon)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(_landmarks(widget.nutrition!),
                  style: TextStyle(fontSize: 12, color: Colors.grey[700])),
            ),
        ],
        const SizedBox(height: 6),
        Text(
          'Indication calculée à partir des ingrédients, pas un conseil '
          'médical. Pour un suivi adapté à ta santé, parles-en à un médecin '
          'ou à un diététicien.',
          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
        ),
      ],
    );
  }

  /// « 185 kcal et 6 g de protéines pour 100 g ; 450 kcal par portion. »
  String _landmarks(RecipeNutrition n) {
    final f = n.per100g;
    final portions = widget.portions;
    final portion =
        portions != null && portions > 0 ? n.perPortion(portions) : null;
    return 'Repères : ${f.kcal.round()} kcal et ${f.proteins.round()} g de '
        'protéines pour 100 g'
        '${portion == null ? '' : ' ; ${portion.kcal.round()} kcal et '
            '${portion.proteins.round()} g de protéines par portion'}.';
  }
}
