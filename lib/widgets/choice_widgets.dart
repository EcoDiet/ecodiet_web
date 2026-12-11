import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

// Pastilles et liste de suggestions partagées par le panneau de filtres et
// la page « Nouvelle recette ».

const _green = AppColors.green;
const _dark = AppColors.text;
const _sand = Color(0xFFF4EFE4);
const _chipText = Color(0xFF3D4A39);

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
        color: selected ? _green : _sand,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[
                  const Icon(Icons.check_rounded,
                      size: 14, color: Colors.white),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected || accent
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: selected
                          ? Colors.white
                          : accent
                              ? _green
                              : _chipText,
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
        padding: const EdgeInsets.only(top: 4),
        child: Material(
          color: Colors.white,
          elevation: 6,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 248),
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 4),
              shrinkWrap: true,
              itemCount: options.length,
              itemBuilder: (context, i) {
                final option = options[i];
                return InkWell(
                  onTap: () => onSelected(option),
                  child: Container(
                    color: i == highlighted ? _sand : null,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    child: Text(
                      option,
                      style: const TextStyle(fontSize: 14, color: _dark),
                    ),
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
