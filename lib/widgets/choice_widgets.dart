import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';

// Pastilles et liste de suggestions partagées par le panneau de filtres et
// la page « Nouvelle recette ».

/// Pastille à cocher : sable, puis verte avec une coche une fois choisie.
class ToggleChip extends StatelessWidget {
  const ToggleChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.accent = false,
    this.semanticsLabel,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Lien « + N » : texte vert, sans état coché.
  final bool accent;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: accent ? null : selected,
      label: semanticsLabel,
      excludeSemantics: semanticsLabel != null,
      child: Material(
        color: selected ? AppColors.green : AppColors.sand,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.m, vertical: AppSpacing.s),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  const Icon(Icons.check_rounded,
                      size: 15, color: Colors.white),
                  const SizedBox(width: AppSpacing.xs),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.label.copyWith(
                      color: selected
                          ? Colors.white
                          : accent
                              ? AppColors.green
                              : AppColors.text,
                    ),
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

/// Liste déroulante de la recherche : carte blanche arrondie, l'option
/// mise en avant au clavier est surlignée.
class SuggestionList extends StatelessWidget {
  const SuggestionList(
      {super.key, required this.options, required this.onSelected});

  final List<String> options;
  final AutocompleteOnSelected<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final highlighted = AutocompleteHighlightedOption.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: Material(
          color: Colors.white,
          elevation: 6,
          shadowColor: Colors.black26,
          borderRadius: AppRadius.field,
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 248),
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              shrinkWrap: true,
              itemCount: options.length,
              itemBuilder: (context, i) {
                final option = options[i];
                return InkWell(
                  onTap: () => onSelected(option),
                  child: Container(
                    color: i == highlighted ? AppColors.sand : null,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: AppSpacing.m),
                    child: Text(option, style: AppTextStyles.body),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
