import 'package:flutter/material.dart';

import '../../services/ecodiet_api.dart';
import '../../services/goal_fit.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/app_list_card.dart';
import '../../widgets/app_message.dart';
import '../create_account/onboarding_options.dart';
import '../create_account/onboarding_widgets.dart';

/// Vrai avec un compte connecté : sans lui, pas d'objectif à choisir.
bool get canChooseGoal => EcoDietApi().canSetGoal;

/// Propose les objectifs de l'inscription, enregistre le choix et le
/// confirme. Vrai si un objectif a été enregistré.
Future<bool> chooseGoal(BuildContext context) async {
  final api = EcoDietApi();
  if (!api.canSetGoal) {
    showAppMessage(context, 'Connecte-toi pour choisir ton objectif.');
    return false;
  }
  final goal = await showDialog<UserGoal>(
    context: context,
    builder: (_) => _GoalPicker(current: currentGoal.value),
  );
  if (goal == null || !context.mounted) return false;
  final saved = await api.saveGoal(goal);
  if (context.mounted) {
    showAppMessage(
        context,
        saved
            ? 'Objectif enregistré : ${goal.label.toLowerCase()}.'
            : 'Enregistrement impossible : vérifie ta connexion.');
  }
  return saved;
}

class _GoalPicker extends StatelessWidget {
  const _GoalPicker({this.current});
  final UserGoal? current;

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Mon objectif',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Chaque recette te dira si elle convient à cet objectif. '
            "C'est une indication, pas un conseil médical.",
            style: AppTextStyles.detail,
          ),
          const SizedBox(height: AppSpacing.m),
          for (final option in goalOptions)
            GoalCard(
              option: option,
              selected: option.value == current?.code,
              onTap: () =>
                  Navigator.pop(context, UserGoal.fromCode(option.value)),
            ),
        ],
      ),
      actions: [
        AppButton.quiet(
            label: 'Annuler', onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}

/// Ligne « Mon objectif » de la page profil, si [canChooseGoal].
class GoalTile extends StatelessWidget {
  const GoalTile({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UserGoal?>(
      valueListenable: currentGoal,
      builder: (context, goal, _) => AppListRow(
        icon: Icons.flag_outlined,
        title: 'Mon objectif',
        subtitle: goal?.label ??
            'Choisis-le : chaque recette te dira si elle te convient',
        onTap: () => chooseGoal(context),
      ),
    );
  }
}
