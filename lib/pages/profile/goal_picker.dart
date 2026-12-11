import 'package:flutter/material.dart';

import '../../services/ecodiet_api.dart';
import '../../services/goal_fit.dart';
import '../create_account/onboarding_options.dart';
import '../create_account/onboarding_widgets.dart';
import '../../utils/app_colors.dart';

const _green = AppColors.green;

/// Propose les objectifs de l'inscription, enregistre le choix et le
/// confirme. Vrai si un objectif a été enregistré.
Future<bool> chooseGoal(BuildContext context) async {
  final api = EcoDietApi();
  if (!api.canSetGoal) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Connecte-toi pour choisir ton objectif.')));
    return false;
  }
  final goal = await showDialog<UserGoal>(
    context: context,
    builder: (_) => _GoalPicker(current: currentGoal.value),
  );
  if (goal == null || !context.mounted) return false;
  final saved = await api.saveGoal(goal);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(saved
          ? 'Objectif enregistré : ${goal.label.toLowerCase()}.'
          : 'Enregistrement impossible : vérifie ta connexion.'),
    ));
  }
  return saved;
}

class _GoalPicker extends StatelessWidget {
  const _GoalPicker({this.current});
  final UserGoal? current;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mon objectif'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Chaque recette te dira si elle convient à cet objectif. '
                "C'est une indication, pas un conseil médical.",
                style: TextStyle(fontSize: 13, color: Colors.grey[700]),
              ),
              const SizedBox(height: 12),
              for (final option in goalOptions)
                GoalCard(
                  option: option,
                  selected: option.value == current?.code,
                  onTap: () =>
                      Navigator.pop(context, UserGoal.fromCode(option.value)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler')),
      ],
    );
  }
}

/// Ligne « Mon objectif » de la page profil.
class GoalTile extends StatelessWidget {
  const GoalTile({super.key});

  @override
  Widget build(BuildContext context) {
    if (!EcoDietApi().canSetGoal) return const SizedBox.shrink();
    return ValueListenableBuilder<UserGoal?>(
      valueListenable: currentGoal,
      builder: (context, goal, _) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey[100]!),
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => chooseGoal(context),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: _green.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.flag_outlined,
                          color: _green, size: 18),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Mon objectif',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.text)),
                          Text(
                            goal?.label ??
                                'Choisis-le : chaque recette te dira si elle te convient',
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey[700]),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right,
                        color: Colors.grey[400], size: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
