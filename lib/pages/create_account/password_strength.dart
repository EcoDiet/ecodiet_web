import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';

/// Score de robustesse de 0 à 4 : longueur ≥ 8, majuscule, chiffre, symbole.
int passwordStrength(String pwd) {
  int strength = 0;
  if (pwd.length >= 8) strength++;
  if (pwd.contains(RegExp(r'[A-Z]'))) strength++;
  if (pwd.contains(RegExp(r'[0-9]'))) strength++;
  if (pwd.contains(RegExp(r'[!@#\$%^&*(),.?":{}|<>]'))) strength++;
  return strength;
}

/// Barre et mot de robustesse du mot de passe ; rien si le champ est vide.
class PasswordStrengthIndicator extends StatefulWidget {
  final TextEditingController controller;

  const PasswordStrengthIndicator({super.key, required this.controller});

  @override
  State<PasswordStrengthIndicator> createState() =>
      PasswordStrengthIndicatorState();
}

class PasswordStrengthIndicatorState extends State<PasswordStrengthIndicator> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_rebuild);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pwd = widget.controller.text;
    if (pwd.isEmpty) return const SizedBox.shrink();

    final strength = passwordStrength(pwd);
    final (color, label) = switch (strength) {
      0 => (AppColors.beigeBorder, ''),
      1 => (AppColors.error, 'Faible'),
      2 => (AppColors.heart, 'Moyen'),
      3 => (AppColors.lightGreen, 'Bon'),
      _ => (AppColors.green, 'Excellent'),
    };
    return Row(
      spacing: AppSpacing.xs,
      children: [
        for (var i = 0; i < 4; i++)
          Expanded(
            child: Container(
              height: AppSpacing.xs,
              decoration: BoxDecoration(
                color: i < strength ? color : AppColors.beigeBorder,
                borderRadius: AppRadius.bar,
              ),
            ),
          ),
        const SizedBox(width: AppSpacing.xs),
        Text(label, style: AppTextStyles.label),
      ],
    );
  }
}
