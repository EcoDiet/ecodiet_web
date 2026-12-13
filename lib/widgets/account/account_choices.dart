import 'package:flutter/material.dart';

import '../../models/account_options.dart';
import '../../utils/app_colors.dart';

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
