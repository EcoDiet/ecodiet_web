import 'package:flutter/material.dart';

import '../../models/account_options.dart';
import '../../utils/app_style.dart';
import '../../widgets/account/account_choices.dart';
import '../../widgets/app_button.dart';
import 'onboarding_widgets.dart';

/// Étape 3 : un objectif, obligatoire.
class GoalStep extends StatelessWidget {
  const GoalStep({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.onContinue,
  });

  final String? selected;
  final ValueChanged<String> onSelect;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return OnboardingStepBody(
      children: [
        const OnboardingQuestion('Quel est ton objectif principal ?'),
        for (final option in goalOptions)
          GoalCard(
            option: option,
            selected: selected == option.value,
            onTap: () => onSelect(option.value),
          ),
        const SizedBox(height: AppSpacing.m),
        AppButton.primary(
            label: 'Continuer',
            onPressed: selected != null ? onContinue : null),
      ],
    );
  }
}

/// Étape 4 : un régime, obligatoire.
class DietStep extends StatelessWidget {
  const DietStep({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.onContinue,
  });

  final String? selected;
  final ValueChanged<String> onSelect;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return OnboardingStepBody(
      children: [
        const OnboardingQuestion('Quel est ton régime alimentaire ?'),
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.s,
          children: [
            for (final option in dietOptions)
              DietChip(
                option: option,
                selected: selected == option.value,
                onTap: () => onSelect(option.value),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        AppButton.primary(
            label: 'Continuer',
            onPressed: selected != null ? onContinue : null),
      ],
    );
  }
}

/// Étape 5 : aucune, une ou plusieurs allergies.
class AllergyStep extends StatelessWidget {
  const AllergyStep({
    super.key,
    required this.selected,
    required this.onToggle,
    required this.onContinue,
  });

  final Set<String> selected;
  final ValueChanged<String> onToggle;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return OnboardingStepBody(
      children: [
        const OnboardingQuestion('As-tu des allergies ou intolérances ?',
            detail: 'Sélectionne tout ce qui s\'applique.'),
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.s,
          children: [
            for (final option in allergyOptions)
              AllergyChip(
                option: option,
                selected: selected.contains(option.value),
                onTap: () => onToggle(option.value),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        AppButton.primary(
            label: selected.isEmpty ? 'Aucune, continuer' : 'Continuer',
            onPressed: onContinue),
      ],
    );
  }
}
