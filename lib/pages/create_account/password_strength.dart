import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';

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

    final colors = [
      Colors.red[400]!,
      Colors.orange[400]!,
      AppColors.lightGreen,
      AppColors.green,
    ];
    final labels = ['Faible', 'Moyen', 'Bon', 'Excellent'];

    return Row(
      children: [
        ...List.generate(
          4,
          (i) => Expanded(
            child: Container(
              height: 4,
              margin: EdgeInsets.only(right: i < 3 ? 4 : 0),
              decoration: BoxDecoration(
                color: i < strength ? colors[strength - 1] : Colors.grey[200],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          strength > 0 ? labels[strength - 1] : '',
          style: TextStyle(
            fontSize: 11,
            color: strength > 0 ? colors[strength - 1] : Colors.transparent,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
