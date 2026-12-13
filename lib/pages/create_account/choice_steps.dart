import 'package:flutter/material.dart';

import '../../models/account_options.dart';
import '../../widgets/account/account_choices.dart';
import 'onboarding_widgets.dart';

/// Étape 3 : un objectif, obligatoire.
class GoalStep extends StatelessWidget {
  final String? selected;
  final ValueChanged<String> onSelect;
  final VoidCallback onContinue;

  const GoalStep({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    return OnboardingStepBody(
      children: [
        const OnboardingIntro(text: 'Quel est ton objectif principal\u00a0?'),
        const SizedBox(height: 16),
        for (final option in goalOptions)
          GoalCard(
            option: option,
            selected: selected == option.value,
            onTap: () => onSelect(option.value),
          ),
        const SizedBox(height: 8),
        OnboardingPrimaryButton(
          label: 'Continuer',
          onPressed: selected != null ? onContinue : null,
        ),
      ],
    );
  }
}

/// Étape 4 : un régime, obligatoire.
class DietStep extends StatelessWidget {
  final String? selected;
  final ValueChanged<String> onSelect;
  final VoidCallback onContinue;

  const DietStep({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    return OnboardingStepBody(
      children: [
        const OnboardingIntro(text: 'Quel est ton régime alimentaire\u00a0?'),
        const SizedBox(height: 24),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final option in dietOptions)
              DietChip(
                option: option,
                selected: selected == option.value,
                onTap: () => onSelect(option.value),
              ),
          ],
        ),
        const SizedBox(height: 32),
        OnboardingPrimaryButton(
          label: 'Continuer',
          onPressed: selected != null ? onContinue : null,
        ),
      ],
    );
  }
}

/// Étape 5 : aucune, une ou plusieurs allergies.
class AllergyStep extends StatelessWidget {
  final Set<String> selected;
  final ValueChanged<String> onToggle;
  final VoidCallback onContinue;

  const AllergyStep({
    super.key,
    required this.selected,
    required this.onToggle,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    return OnboardingStepBody(
      children: [
        const OnboardingIntro(
            text: 'As-tu des allergies ou intolérances\u00a0?'),
        const SizedBox(height: 4),
        Text(
          'Sélectionne tout ce qui s\'applique.',
          style: TextStyle(fontSize: 12, color: Colors.grey[400]),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final option in allergyOptions)
              AllergyChip(
                option: option,
                selected: selected.contains(option.value),
                onTap: () => onToggle(option.value),
              ),
          ],
        ),
        const SizedBox(height: 32),
        OnboardingPrimaryButton(
          label: selected.isEmpty ? 'Aucune, continuer' : 'Continuer',
          onPressed: onContinue,
        ),
      ],
    );
  }
}
