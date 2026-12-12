import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_search_field.dart';
import '../../widgets/choice_widgets.dart';
import '../../widgets/removable_chip.dart';

// Les trois façons de choisir du panneau de filtres.

/// Barre de choix unique (« Tous / A / A ou B / A à C ») : compacte, sans
/// passage à la ligne.
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<(String, T)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration:
          const ShapeDecoration(color: AppColors.sand, shape: StadiumBorder()),
      child: Row(
        children: [
          for (final (label, value) in options)
            Expanded(child: _segment(label, value == selected, value)),
        ],
      ),
    );
  }

  Widget _segment(String label, bool on, T value) {
    return Semantics(
      container: true,
      button: true,
      selected: on,
      child: Material(
        color: on ? AppColors.green : Colors.transparent,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => onChanged(value),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: AppTextStyles.label
                      .copyWith(color: on ? Colors.white : AppColors.text),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Interrupteur oui/non avec son libellé (toute la ligne est cliquable).
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final bool value;

  /// `null` : indisponible (par exemple sans objectif choisi).
  final ValueChanged<bool>? onChanged;
  final String? hint;

  /// Éteint : rail clair bordé et pastille grise, bien lisibles.
  static const _offThumb = Color(0xFF8A8F86);
  static const _offOutline = Color(0xFFB9AE98);

  static WidgetStateProperty<Color> _color(
          {required Color on, required Color off}) =>
      WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? on : off);

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return MergeSemantics(
      child: InkWell(
        borderRadius: AppRadius.field,
        onTap: onChanged == null ? null : () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: onChanged == null
                          ? AppTextStyles.body.copyWith(color: AppColors.muted)
                          : AppTextStyles.body,
                    ),
                    if (hint case final hint?)
                      Text(hint, style: AppTextStyles.detail),
                  ],
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                thumbColor: _color(on: Colors.white, off: _offThumb),
                trackOutlineColor:
                    _color(on: Colors.transparent, off: _offOutline),
                trackColor: _color(on: AppColors.green, off: AppColors.sand),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Liste longue (ingrédients, ustensiles) : une recherche avec sa liste
/// déroulante, puis les choix faits en pastilles à retirer.
class SearchSelect extends StatefulWidget {
  const SearchSelect({
    super.key,
    required this.hint,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final String hint;
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  State<SearchSelect> createState() => _SearchSelectState();
}

class _SearchSelectState extends State<SearchSelect> {
  TextEditingController? _field;
  FocusNode? _focus;

  Iterable<String> _matching(TextEditingValue value) {
    final query = value.text.trim().toLowerCase();
    return widget.options
        .where((option) =>
            !widget.selected.contains(option) &&
            (query.isEmpty || option.toLowerCase().contains(query)))
        .take(8);
  }

  void _add(String choice) {
    widget.onChanged({...widget.selected, choice});
    // Champ vidé et liste fermée : le choix apparaît en pastille juste en
    // dessous, sans être caché par la liste.
    _field?.clear();
    _focus?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Autocomplete<String>(
          optionsBuilder: _matching,
          onSelected: _add,
          optionsViewBuilder: (context, onSelected, options) =>
              SuggestionList(options: options.toList(), onSelected: onSelected),
          fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
            _field = controller;
            _focus = focusNode;
            return AppSearchField(
              controller: controller,
              focusNode: focusNode,
              hint: widget.hint,
            );
          },
        ),
        if (widget.selected.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.s),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final value in widget.selected)
                RemovableChip(
                  label: value,
                  semanticsLabel: 'Retirer $value',
                  onRemove: () =>
                      widget.onChanged({...widget.selected}..remove(value)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
