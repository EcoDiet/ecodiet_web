import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';

/// Champ de saisie blanc à bordure fine, avec son libellé au-dessus.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.autofocus = false,
    this.textCapitalization = TextCapitalization.none,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool autofocus;
  final TextCapitalization textCapitalization;

  static OutlineInputBorder _border(Color color, double width) =>
      OutlineInputBorder(
        borderRadius: AppRadius.field,
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Lu avec le champ, pas une deuxième fois à part.
        ExcludeSemantics(child: Text(label, style: AppTextStyles.label)),
        const SizedBox(height: AppSpacing.xs),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            autofocus: autofocus,
            textCapitalization: textCapitalization,
            style: AppTextStyles.body,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: AppTextStyles.body.copyWith(color: AppColors.muted),
              filled: true,
              fillColor: Colors.white,
              // Sur ordinateur, Material dessinerait sinon un cadre plus petit.
              visualDensity: VisualDensity.standard,
              constraints: const BoxConstraints(minHeight: AppSizes.field),
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: AppSpacing.m),
              enabledBorder: _border(AppColors.fieldBorder, 1),
              focusedBorder: _border(AppColors.green, 2),
            ),
          ),
        ),
      ],
    );
  }
}
