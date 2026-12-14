import 'package:flutter/material.dart';

import '../app_button.dart';
import '../app_text_field.dart';

/// Mot de passe masqué, avec « Afficher » ou « Masquer » dans le champ.
class PasswordField extends StatelessWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.obscure,
    required this.onToggle,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final bool obscure;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      controller: controller,
      label: label,
      hint: hint,
      obscureText: obscure,
      autofillHints: null,
      trailing: Tooltip(
        message:
            obscure ? 'Afficher le mot de passe' : 'Masquer le mot de passe',
        child: AppButton.quiet(
            label: obscure ? 'Afficher' : 'Masquer', onPressed: onToggle),
      ),
    );
  }
}
