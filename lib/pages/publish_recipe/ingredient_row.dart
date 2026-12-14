import 'package:flutter/material.dart';

import '../../rules/draft_ingredients.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/choice_widgets.dart';
import 'publish_recipe_controller.dart' show IngredientInput;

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
          width: 34,
          child: Center(child: _LineStatusIcon(status: input.status))),
      AppIconButton(
        icon: Icons.close_rounded,
        tooltip: 'Retirer cet ingrédient',
        onPressed: onRemove,
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.m),
      child: LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth >= 480) {
          return Row(children: [
            quantity,
            const SizedBox(width: AppSpacing.s),
            unit,
            const SizedBox(width: AppSpacing.s),
            name,
            ...trailing,
          ]);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [name, ...trailing]),
            const SizedBox(height: AppSpacing.s),
            Row(children: [
              quantity,
              const SizedBox(width: AppSpacing.s),
              unit
            ]),
          ],
        );
      }),
    );
  }

  Widget _quantityField() => SizedBox(
        width: 80,
        child: Semantics(
          label: 'Quantité',
          child: TextField(
            controller: input.quantity,
            textAlignVertical: TextAlignVertical.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: AppTextStyles.body,
            decoration: appFieldDecoration(hint: 'Qté'),
            onChanged: (_) => onTyped(),
          ),
        ),
      );

  Widget _unitField() => SizedBox(
        width: 136,
        child: Semantics(
          label: 'Unité',
          child: DropdownButtonFormField<IngredientUnit>(
            initialValue: input.unit,
            isExpanded: true,
            isDense: true,
            borderRadius: AppRadius.field,
            dropdownColor: Colors.white,
            style: AppTextStyles.body,
            decoration: appFieldDecoration(),
            items: [
              for (final unit in IngredientUnit.values)
                DropdownMenuItem(
                  value: unit,
                  child: Text(unit.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (unit) => onUnitChanged(unit ?? input.unit),
          ),
        ),
      );

  Widget _nameField() => RawAutocomplete<String>(
        textEditingController: input.name,
        focusNode: input.focus,
        optionsBuilder: (value) => matchingSuggestions(suggestions, value.text),
        onSelected: (_) => onTyped(),
        fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
            Semantics(
          label: 'Ingrédient',
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            textAlignVertical: TextAlignVertical.center,
            style: AppTextStyles.body,
            decoration: appFieldDecoration(hint: 'Ingrédient (ex. tomate)'),
            onChanged: (_) => onTyped(),
            onSubmitted: (_) => onSubmitted(),
          ),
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
          child: Icon(Icons.check_circle_rounded,
              color: AppColors.green, size: AppSizes.icon),
        );
      case LineStatus.negligible:
        return const Tooltip(
          message: 'Négligeable (eau, sel…) : sans effet sur le score',
          child: Icon(Icons.remove_circle_outline_rounded,
              color: AppColors.muted, size: AppSizes.icon),
        );
      case LineStatus.unknown:
        return const Tooltip(
          message:
              'Pas reconnu : ne compte pas dans le score. Essaie une suggestion.',
          child: Icon(Icons.help_outline_rounded,
              color: AppColors.heart, size: AppSizes.icon),
        );
    }
  }
}
