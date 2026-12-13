import 'package:flutter/material.dart';

import '../../rules/draft_ingredients.dart';
import '../../utils/app_colors.dart';
import '../../widgets/choice_widgets.dart';
import 'publish_recipe_controller.dart' show IngredientInput;
import 'publish_recipe_widgets.dart';

/// Une ligne d'ingrédient : quantité, unité, produit et pastille « compte dans
/// le score ». Une ligne sur ordinateur ; sur téléphone, le produit d'abord
/// puis la quantité dessous, pour que le nom reste lisible.
class IngredientRow extends StatelessWidget {
  const IngredientRow({
    super.key,
    required this.input,
    required this.suggestions,
    required this.onTyped,
    required this.onUnitChanged,
    required this.onRemove,
  });

  final IngredientInput input;
  final List<String> suggestions;

  /// Quantité ou produit modifié, au clavier ou par une suggestion.
  final VoidCallback onTyped;
  final ValueChanged<IngredientUnit> onUnitChanged;

  /// `null` pour la dernière ligne restante, qu'on ne peut pas retirer.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final quantity = _quantityField();
    final unit = _unitField();
    final name = Expanded(child: _nameField());
    final trailing = [
      SizedBox(
          width: 30,
          child: Center(child: _LineStatusIcon(status: input.status))),
      IconButton(
        tooltip: 'Retirer cet ingrédient',
        visualDensity: VisualDensity.compact,
        icon: const Icon(Icons.close_rounded, size: 18),
        color: AppColors.mutedOlive,
        onPressed: onRemove,
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth >= 480) {
          return Row(children: [
            quantity,
            const SizedBox(width: 6),
            unit,
            const SizedBox(width: 6),
            name,
            ...trailing,
          ]);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [name, ...trailing]),
            const SizedBox(height: 6),
            Row(children: [quantity, const SizedBox(width: 6), unit]),
          ],
        );
      }),
    );
  }

  Widget _quantityField() => SizedBox(
        width: 72,
        child: TextField(
          controller: input.quantity,
          textAlignVertical: TextAlignVertical.center,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: publishFieldDecoration(hint: 'Qté'),
          onChanged: (_) => onTyped(),
        ),
      );

  Widget _unitField() => SizedBox(
        width: 118,
        child: DropdownButtonFormField<IngredientUnit>(
          initialValue: input.unit,
          isExpanded: true,
          isDense: true,
          borderRadius: BorderRadius.circular(10),
          dropdownColor: Colors.white,
          decoration: publishFieldDecoration(),
          items: [
            for (final unit in IngredientUnit.values)
              DropdownMenuItem(
                value: unit,
                child: Text(unit.label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14)),
              ),
          ],
          onChanged: (unit) => onUnitChanged(unit ?? input.unit),
        ),
      );

  Widget _nameField() => RawAutocomplete<String>(
        textEditingController: input.name,
        focusNode: input.focus,
        optionsBuilder: (value) => matchingSuggestions(suggestions, value.text),
        onSelected: (_) => onTyped(),
        fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
            TextField(
          controller: controller,
          focusNode: focusNode,
          textAlignVertical: TextAlignVertical.center,
          decoration: publishFieldDecoration(hint: 'Ingrédient (ex. tomate)'),
          onChanged: (_) => onTyped(),
          onSubmitted: (_) => onSubmitted(),
        ),
        optionsViewBuilder: (context, onSelected, options) =>
            SuggestionList(options: options.toList(), onSelected: onSelected),
      );
}

/// Comment le calcul des scores voit la ligne ; rien pour une ligne vide.
class _LineStatusIcon extends StatelessWidget {
  const _LineStatusIcon({required this.status});

  final LineStatus? status;

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case null:
        return const SizedBox.shrink();
      case LineStatus.recognized:
        return const Tooltip(
          message: 'Reconnu : compte dans le score carbone',
          child: Icon(Icons.check_circle, color: AppColors.green, size: 20),
        );
      case LineStatus.negligible:
        return Tooltip(
          message: 'Négligeable (eau, sel…) : sans effet sur le score',
          child: Icon(Icons.remove_circle_outline,
              color: Colors.grey[500], size: 20),
        );
      case LineStatus.unknown:
        return const Tooltip(
          message:
              'Pas reconnu : ne compte pas dans le score. Essaie une suggestion.',
          child:
              Icon(Icons.help_outline, color: AppColors.orangeDark, size: 20),
        );
    }
  }
}
