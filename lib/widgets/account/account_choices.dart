import 'package:flutter/material.dart';

import '../../models/account_options.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';

/// Carte d'un objectif : icône, nom et explication ; verte une fois choisie.
class GoalCard extends StatelessWidget {
  const GoalCard({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final GoalOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s),
      child: Semantics(
        label: '${option.label} : ${option.sub}',
        selected: selected,
        button: true,
        child: Material(
          color: selected ? AppColors.greenTint : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.card,
            side: selected
                ? const BorderSide(color: AppColors.green, width: 2)
                : const BorderSide(color: AppColors.fieldBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            // Déjà lu dans l'annonce ci-dessus. Le bouton, lui, reste dehors :
            // sinon Tab ne l'atteint plus avec un lecteur d'écran.
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.m),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.m),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.green : AppColors.greenTint,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(option.icon,
                          size: AppSizes.icon,
                          color: selected ? Colors.white : AppColors.green),
                    ),
                    const SizedBox(width: AppSpacing.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(option.label, style: AppTextStyles.bodyStrong),
                          Text(option.sub, style: AppTextStyles.detail),
                        ],
                      ),
                    ),
                    if (selected) ...[
                      const SizedBox(width: AppSpacing.s),
                      const Icon(Icons.check_circle_rounded,
                          color: AppColors.green, size: AppSizes.icon),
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
}

/// Pastille d'un régime ; un seul choix.
class DietChip extends StatelessWidget {
  const DietChip({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final DietOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _ChoiceChip(
      leading: _emoji(option.emoji),
      label: option.label,
      selected: selected,
      onTap: onTap);
}

/// Pastille d'une allergie ; plusieurs choix possibles.
class AllergyChip extends StatelessWidget {
  const AllergyChip({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final AllergyOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _ChoiceChip(
      leading: _emoji(option.emoji),
      label: option.label,
      selected: selected,
      onTap: onTap);
}

/// Pastille d'un genre ; un seul choix.
class GenderChip extends StatelessWidget {
  const GenderChip({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _ChoiceChip(
      leading: Icon(icon,
          size: AppSizes.smallIcon,
          color: selected ? Colors.white : AppColors.text),
      label: label,
      selected: selected,
      onTap: onTap);
}

Widget _emoji(String emoji) => Text(emoji, style: AppTextStyles.body);

/// Pastille blanche à contour, verte une fois choisie.
class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.leading,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Widget leading;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.green : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(
              color: selected ? AppColors.green : AppColors.fieldBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          // Comme dans [GoalCard].
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(minHeight: AppSizes.touchTarget),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.m, vertical: AppSpacing.s),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    leading,
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Text(label,
                          style: AppTextStyles.label.copyWith(
                              color: selected ? Colors.white : AppColors.text)),
                    ),
                    // Pas la couleur seule : une coche aussi.
                    if (selected) ...[
                      const SizedBox(width: AppSpacing.xs),
                      const Icon(Icons.check_rounded,
                          size: AppSizes.smallIcon, color: Colors.white),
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
}
