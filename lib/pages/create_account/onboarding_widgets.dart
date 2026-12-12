import 'package:flutter/material.dart';

import 'onboarding_options.dart';
import '../../utils/app_colors.dart';

/// Cadre des étapes 1 à 5 : contenu défilant, aligné à gauche.
class OnboardingStepBody extends StatelessWidget {
  final List<Widget> children;

  const OnboardingStepBody({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

/// Question ou explication en haut d'une étape.
class OnboardingIntro extends StatelessWidget {
  final String text;

  const OnboardingIntro({super.key, required this.text});

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(fontSize: 13, color: Colors.grey[600]),
      );
}

/// Libellé de champ du formulaire.
class OnboardingLabel extends StatelessWidget {
  final String text;

  const OnboardingLabel({
    super.key,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
      ),
    );
  }
}

/// Décoration commune des champs texte de l'inscription.
InputDecoration onboardingFieldDecoration(String hint,
    {Widget? suffixIcon, Widget? prefixIcon}) {
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: Colors.grey),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: Colors.grey.shade300),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: AppColors.lightGreen, width: 2),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    suffixIcon: suffixIcon,
    prefixIcon: prefixIcon,
  );
}

/// Bouton principal vert (grisé si `onPressed` est null).
class OnboardingPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const OnboardingPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor:
              onPressed != null ? AppColors.green : Colors.grey[300],
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 0,
        ),
        child: Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// Choix du genre (étape 2). Renvoie un `Expanded` : à placer dans une `Row`.
class GenderChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const GenderChip({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        label: label,
        selected: selected,
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.green : Colors.white,
              border: Border.all(
                color: selected ? AppColors.green : Colors.grey.shade300,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon,
                    size: 16, color: selected ? Colors.white : AppColors.text),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: selected ? Colors.white : AppColors.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Carte objectif (étape 3).
class GoalCard extends StatelessWidget {
  final GoalOption option;
  final bool selected;
  final VoidCallback onTap;

  const GoalCard({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${option.label} : ${option.sub}',
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.green.withValues(alpha: 0.06)
                : Colors.white,
            border: Border.all(
              color: selected ? AppColors.green : Colors.grey.shade200,
              width: selected ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: selected
                      ? AppColors.green.withValues(alpha: 0.12)
                      : AppColors.paleGreen.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  option.icon,
                  size: 22,
                  color: selected ? AppColors.green : AppColors.lightGreen,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.label,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      option.sub,
                      style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                    ),
                  ],
                ),
              ),
              if (selected)
                const Icon(Icons.check_circle,
                    color: AppColors.green, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

/// Puce régime (étape 4).
class DietChip extends StatelessWidget {
  final DietOption option;
  final bool selected;
  final VoidCallback onTap;

  const DietChip({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => _EmojiChoiceChip(
        emoji: option.emoji,
        label: option.label,
        selected: selected,
        onTap: onTap,
        horizontalPadding: 18,
        emojiSize: 20,
        labelSize: 14,
      );
}

/// Puce allergie (étape 5), sélection multiple.
class AllergyChip extends StatelessWidget {
  final AllergyOption option;
  final bool selected;
  final VoidCallback onTap;

  const AllergyChip({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => _EmojiChoiceChip(
        emoji: option.emoji,
        label: option.label,
        selected: selected,
        onTap: onTap,
        horizontalPadding: 16,
        emojiSize: 18,
        labelSize: 13,
      );
}

/// Puce arrondie avec emoji, commune aux régimes et aux allergies (seules
/// les tailles changent).
class _EmojiChoiceChip extends StatelessWidget {
  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double horizontalPadding;
  final double emojiSize;
  final double labelSize;

  const _EmojiChoiceChip({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.horizontalPadding,
    required this.emojiSize,
    required this.labelSize,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding:
              EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.green : Colors.white,
            border: Border.all(
              color: selected ? AppColors.green : Colors.grey.shade300,
              width: 1.5,
            ),
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 4,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: TextStyle(fontSize: emojiSize)),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: labelSize,
                  fontWeight: FontWeight.w500,
                  color: selected ? Colors.white : AppColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
