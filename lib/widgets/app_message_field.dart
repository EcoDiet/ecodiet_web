import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';
import 'app_button.dart';

/// Champ d'un texte à publier : il grandit avec le texte, jusqu'à cinq lignes,
/// et garde son bouton d'envoi à droite. Le bouton attend un texte, puis la
/// fin de l'envoi ([busy]).
class AppMessageField extends StatelessWidget {
  const AppMessageField({
    super.key,
    required this.controller,
    required this.hint,
    required this.sendTooltip,
    required this.onSend,
    this.maxLength,
    this.busy = false,
  });

  final TextEditingController controller;
  final String hint;
  final String sendTooltip;
  final VoidCallback onSend;
  final int? maxLength;
  final bool busy;

  static OutlineInputBorder _border(Color color, double width) =>
      OutlineInputBorder(
        borderRadius: AppRadius.field,
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      minLines: 1,
      maxLines: 5,
      maxLength: maxLength,
      textInputAction: TextInputAction.newline,
      style: AppTextStyles.body,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppTextStyles.body.copyWith(color: AppColors.muted),
        counterStyle: AppTextStyles.detail,
        filled: true,
        fillColor: Colors.white,
        // Sur ordinateur, Material dessinerait sinon un cadre plus petit.
        visualDensity: VisualDensity.standard,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: AppSpacing.m),
        enabledBorder: _border(AppColors.fieldBorder, 1),
        focusedBorder: _border(AppColors.green, 2),
        suffixIcon: ValueListenableBuilder(
          valueListenable: controller,
          builder: (context, value, _) => AppIconButton(
            icon: Icons.send_rounded,
            tooltip: sendTooltip,
            color: AppColors.green,
            busy: busy,
            onPressed: value.text.trim().isEmpty ? null : onSend,
          ),
        ),
      ),
    );
  }
}
