import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';

/// Champ de recherche blanc à bordure fine, avec une loupe. Une croix pour
/// l'effacer apparaît si [onClear] est donné.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    required this.hint,
    this.focusNode,
    this.onChanged,
    this.onClear,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;

  static OutlineInputBorder _border(Color color, double width) =>
      OutlineInputBorder(
        borderRadius: AppRadius.field,
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      textAlignVertical: TextAlignVertical.center,
      style: AppTextStyles.body,
      decoration: InputDecoration(
        hintText: hint,
        hintMaxLines: 1,
        hintStyle: AppTextStyles.body.copyWith(color: AppColors.muted),
        prefixIcon: const Icon(Icons.search_rounded,
            size: AppSizes.icon, color: AppColors.muted),
        suffixIcon: onClear == null
            ? null
            : IconButton(
                tooltip: 'Effacer',
                icon: const Icon(Icons.close,
                    size: AppSizes.smallIcon, color: AppColors.muted),
                onPressed: onClear,
              ),
        filled: true,
        fillColor: Colors.white,
        // Sur ordinateur, Material dessinerait sinon un cadre plus petit.
        visualDensity: VisualDensity.standard,
        isDense: true,
        constraints: const BoxConstraints(minHeight: AppSizes.field),
        contentPadding: const EdgeInsets.symmetric(vertical: AppSpacing.m),
        enabledBorder: _border(AppColors.fieldBorder, 1),
        focusedBorder: _border(AppColors.green, 2),
      ),
    );
  }
}
