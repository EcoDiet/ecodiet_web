import 'package:flutter/material.dart';

import '../../services/carbon_calculator.dart';
import '../../services/goal_fit.dart';
import '../../services/nutrition_calculator.dart';
import 'home_models.dart';
import 'recipe_filtering.dart' show isDietRegime;

/// « A », « A ou B », « A à C » : notes au plus égales à la lettre d'indice
/// [index] (0 pour A).
String gradeRangeLabel(int index) =>
    const ['A', 'A ou B', 'A à C', 'A à D', 'A à E'][index];

/// « ★ 4 et plus ».
String minRatingLabel(double rating) =>
    '★ ${rating.toStringAsFixed(rating == rating.roundToDouble() ? 0 : 1).replaceAll('.', ',')} et plus';

/// « Voir 42 recettes », « Voir 1 recette », « Aucune recette ».
String showRecipesLabel(int count) => count == 0
    ? 'Aucune recette'
    : 'Voir $count recette${count > 1 ? 's' : ''}';

const _green = Color(0xFF2F6B3F);
const _dark = Color(0xFF1F2E1F);
const _muted = Color(0xFF5C6B58);
const _sand = Color(0xFFF4EFE4);
const _line = Color(0xFFECE4D3);
const _chipText = Color(0xFF3D4A39);

/// Tranches de temps proposées : (libellé, minimum, maximum) en minutes.
const _timeRanges = <(String, int?, int?)>[
  ('Tous', null, null),
  ('< 30 min', null, 29),
  ('30–60', 30, 60),
  ('1–2 h', 61, 120),
  ('> 2 h', 121, null),
];

class DesktopFilterDrawerContent extends StatelessWidget {
  final RecipeFilters initialFilters;
  final List<String> ingredientOptions;
  final List<String> utensilOptions;
  final List<String> dietOptions;
  final List<String> allergenOptions;
  final ValueChanged<RecipeFilters> onApply;

  /// Nombre de recettes que donneraient ces filtres (bouton du bas).
  final int Function(RecipeFilters filters) countFor;

  const DesktopFilterDrawerContent({
    super.key,
    required this.initialFilters,
    required this.ingredientOptions,
    required this.utensilOptions,
    required this.dietOptions,
    required this.allergenOptions,
    required this.onApply,
    required this.countFor,
  });

  @override
  Widget build(BuildContext context) {
    return FilterPanel(
      initialFilters: initialFilters,
      ingredientOptions: ingredientOptions,
      utensilOptions: utensilOptions,
      dietOptions: dietOptions,
      allergenOptions: allergenOptions,
      onApply: onApply,
      countFor: countFor,
      onClose: () => Navigator.of(context).maybePop(),
    );
  }
}

class MobileFilterSheetContent extends StatelessWidget {
  final RecipeFilters initialFilters;
  final List<String> ingredientOptions;
  final List<String> utensilOptions;
  final List<String> dietOptions;
  final List<String> allergenOptions;
  final ValueChanged<RecipeFilters> onApply;

  /// Nombre de recettes que donneraient ces filtres (bouton du bas).
  final int Function(RecipeFilters filters) countFor;

  const MobileFilterSheetContent({
    super.key,
    required this.initialFilters,
    required this.ingredientOptions,
    required this.utensilOptions,
    required this.dietOptions,
    required this.allergenOptions,
    required this.onApply,
    required this.countFor,
  });

  @override
  Widget build(BuildContext context) {
    return FilterPanel(
      initialFilters: initialFilters,
      ingredientOptions: ingredientOptions,
      utensilOptions: utensilOptions,
      dietOptions: dietOptions,
      allergenOptions: allergenOptions,
      onApply: onApply,
      countFor: countFor,
      onClose: () => Navigator.of(context).maybePop(),
    );
  }
}

/// Panneau de filtres (tiroir à droite sur ordinateur, feuille du bas sur
/// téléphone) : des sections sans cadre, des pastilles pour les listes
/// courtes, une recherche pour les longues, et un bouton qui annonce le
/// nombre de recettes avant de valider.
class FilterPanel extends StatefulWidget {
  final RecipeFilters initialFilters;
  final List<String> ingredientOptions;
  final List<String> utensilOptions;
  final List<String> dietOptions;
  final List<String> allergenOptions;
  final ValueChanged<RecipeFilters> onApply;
  final int Function(RecipeFilters filters) countFor;
  final VoidCallback onClose;

  const FilterPanel({
    super.key,
    required this.initialFilters,
    required this.ingredientOptions,
    required this.utensilOptions,
    required this.dietOptions,
    required this.allergenOptions,
    required this.onApply,
    required this.countFor,
    required this.onClose,
  });

  @override
  State<FilterPanel> createState() => _FilterPanelState();
}

class _FilterPanelState extends State<FilterPanel> {
  /// Au-delà, les allergènes se replient derrière « + N ».
  static const _allergensShown = 9;

  late RecipeFilters _draft;
  late bool _utensilsOpen;
  bool _allAllergens = false;

  @override
  void initState() {
    super.initState();
    _draft = widget.initialFilters.copy();
    _utensilsOpen = _draft.utensils.isNotEmpty;
  }

  void _update(VoidCallback change) => setState(change);

  void _apply() => widget.onApply(_draft.copy());

  @override
  Widget build(BuildContext context) {
    final count = widget.countFor(_draft);
    final sections = <Widget>[
      _section('Temps', [_timeSelector()]),
      _dishSection(),
      _section('Ingrédients', [
        _SearchSelect(
          hintText: 'Ajouter un ingrédient…',
          options: widget.ingredientOptions,
          selected: _draft.ingredients,
          onChanged: (values) => _update(() => _draft.ingredients = values),
        ),
      ]),
      _section('Sans ces allergènes', [_allergenChips()]),
      _scoresSection(),
      _switchesSection(),
      _utensilsSection(),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        const Divider(height: 1, color: _line),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.zero,
            itemCount: sections.length,
            separatorBuilder: (_, __) => const Divider(height: 1, color: _line),
            itemBuilder: (_, i) => sections[i],
          ),
        ),
        const Divider(height: 1, color: _line),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 16, 16),
          child: Row(
            children: [
              TextButton(
                onPressed: _draft.activeCount == 0
                    ? null
                    : () => _update(_draft.reset),
                style: TextButton.styleFrom(foregroundColor: _green),
                child: const Text(
                  'Tout effacer',
                  style: TextStyle(decoration: TextDecoration.underline),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    onPressed: _apply,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _green,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    child: Text(
                      showRecipesLabel(count),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _header() {
    final active = _draft.activeCount;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 8, 10),
      child: Row(
        children: [
          const Text(
            'Filtres',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: _dark,
            ),
          ),
          if (active > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: _green,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$active',
                semanticsLabel:
                    '$active filtre${active > 1 ? 's' : ''} choisi${active > 1 ? 's' : ''}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.close_rounded, color: _muted),
            tooltip: 'Fermer',
            onPressed: widget.onClose,
          ),
        ],
      ),
    );
  }

  /// Titre discret puis contenu ; les sections sont séparées par un trait.
  Widget _section(String title, List<Widget> children) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title(title),
          ...children,
        ],
      ),
    );
  }

  Widget _title(String text, {double top = 0}) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: _muted,
          ),
        ),
      );

  Widget _timeSelector() {
    final selected = _timeRanges.indexWhere(
        (r) => r.$2 == _draft.minTimeMinutes && r.$3 == _draft.maxTimeMinutes);
    return Segmented<int>(
      options: [
        for (var i = 0; i < _timeRanges.length; i++) (_timeRanges[i].$1, i),
      ],
      selected: selected,
      onChanged: (i) => _update(() {
        _draft.minTimeMinutes = _timeRanges[i].$2;
        _draft.maxTimeMinutes = _timeRanges[i].$3;
      }),
    );
  }

  /// Types de plat puis régimes, chacun en pastilles : ce sont des listes
  /// courtes, une recherche n'y apporte rien.
  Widget _dishSection() {
    final types = widget.dietOptions.where((o) => !isDietRegime(o)).toList();
    final regimes = widget.dietOptions.where(isDietRegime).toList();
    return _section('Type de plat', [
      _toggleChips(types, _draft.diets),
      if (regimes.isNotEmpty) ...[
        _title('Régime', top: 14),
        _toggleChips(regimes, _draft.diets),
      ],
    ]);
  }

  Widget _toggleChips(List<String> options, Set<String> selected) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final option in options)
          ToggleChip(
            label: option,
            selected: selected.contains(option),
            onTap: () => _update(() {
              if (!selected.remove(option)) selected.add(option);
            }),
          ),
      ],
    );
  }

  Widget _allergenChips() {
    final options = widget.allergenOptions;
    final hidden = options.length - _allergensShown;
    if (_allAllergens || hidden <= 1) {
      return _toggleChips(options, _draft.allergens);
    }
    // Les choix déjà faits restent visibles même repliés.
    final shown = [
      ...options.take(_allergensShown),
      ...options
          .skip(_allergensShown)
          .where((o) => _draft.allergens.contains(o)),
    ];
    final rest = options.length - shown.length;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final option in shown)
          ToggleChip(
            label: option,
            selected: _draft.allergens.contains(option),
            onTap: () => _update(() {
              if (!_draft.allergens.remove(option)) {
                _draft.allergens.add(option);
              }
            }),
          ),
        if (rest > 0)
          ToggleChip(
            label: '+ $rest',
            semanticsLabel: 'Voir les $rest autres allergènes',
            selected: false,
            accent: true,
            onTap: () => setState(() => _allAllergens = true),
          ),
      ],
    );
  }

  Widget _scoresSection() {
    List<(String, T?)> grades<T>(List<T> values) => [
          ('Tous', null),
          for (var i = 0; i < 3; i++) (gradeRangeLabel(i), values[i]),
        ];
    return _section('Impact carbone', [
      Segmented<CarbonGrade?>(
        options: grades(CarbonGrade.values),
        selected: _draft.maxCarbonGrade,
        onChanged: (v) => _update(() => _draft.maxCarbonGrade = v),
      ),
      _title('Score santé', top: 14),
      Segmented<HealthGrade?>(
        options: grades(HealthGrade.values),
        selected: _draft.maxHealthGrade,
        onChanged: (v) => _update(() => _draft.maxHealthGrade = v),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          'Les recettes sans estimation sont écartées par ces deux filtres.',
          style: TextStyle(fontSize: 11.5, color: Colors.grey[600]),
        ),
      ),
      _title('Note des membres', top: 14),
      Segmented<double?>(
        options: const [
          ('Toutes', null),
          ('3 ★ et +', 3.0),
          ('4 ★ et +', 4.0),
          ('4,5 ★ et +', 4.5),
        ],
        selected: _draft.minRating,
        onChanged: (v) => _update(() => _draft.minRating = v),
      ),
    ]);
  }

  Widget _switchesSection() {
    final goal = currentGoal.value;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
      child: Column(
        children: [
          SwitchRow(
            label: 'De saison uniquement',
            value: _draft.inSeasonOnly,
            onChanged: (v) => _update(() => _draft.inSeasonOnly = v),
          ),
          SwitchRow(
            label: 'Adaptées à mon objectif',
            hint: goal == null
                ? 'Choisis ton objectif dans ton profil.'
                : goal.label,
            value: goal != null && _draft.goalFitOnly,
            onChanged: goal == null
                ? null
                : (v) => _update(() => _draft.goalFitOnly = v),
          ),
          SwitchRow(
            label: 'Recettes des membres uniquement',
            value: _draft.membersOnly,
            onChanged: (v) => _update(() => _draft.membersOnly = v),
          ),
        ],
      ),
    );
  }

  /// Repliée par défaut : un filtre rarement utile.
  Widget _utensilsSection() {
    final count = _draft.utensils.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _utensilsOpen = !_utensilsOpen),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
            child: Row(
              children: [
                const Text(
                  'Ustensiles',
                  style: TextStyle(fontSize: 14, color: _dark),
                ),
                if (count > 0)
                  Text('  ·  $count',
                      style: const TextStyle(
                          fontSize: 14,
                          color: _green,
                          fontWeight: FontWeight.w600)),
                const Spacer(),
                Icon(
                  _utensilsOpen ? Icons.expand_less : Icons.expand_more,
                  color: _muted,
                  semanticLabel: _utensilsOpen ? 'Replier' : 'Déplier',
                ),
              ],
            ),
          ),
        ),
        if (_utensilsOpen)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            child: _SearchSelect(
              hintText: 'Four, poêle, casserole…',
              options: widget.utensilOptions,
              selected: _draft.utensils,
              onChanged: (values) => _update(() => _draft.utensils = values),
            ),
          ),
      ],
    );
  }
}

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
      decoration: BoxDecoration(
        color: _sand,
        borderRadius: BorderRadius.circular(10),
      ),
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
        color: on ? Colors.white : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: on
              ? const BorderSide(color: Color(0xFFD9CFBB), width: 0.5)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => onChanged(value),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                    color: on ? _dark : _chipText,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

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
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight:
                        selected || accent ? FontWeight.w600 : FontWeight.w500,
                    color: selected
                        ? Colors.white
                        : accent
                            ? _green
                            : _chipText,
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

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: enabled ? () => onChanged!(!value) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        color: enabled ? _dark : Colors.grey[600],
                      ),
                    ),
                    if (hint != null)
                      Text(
                        hint!,
                        style:
                            TextStyle(fontSize: 11.5, color: Colors.grey[600]),
                      ),
                  ],
                ),
              ),
              Switch(
                value: value,
                onChanged: onChanged,
                // Éteint : rail clair bordé et pastille grise, bien lisibles.
                thumbColor: WidgetStateProperty.resolveWith((states) =>
                    states.contains(WidgetState.selected)
                        ? Colors.white
                        : const Color(0xFF8A8F86)),
                trackOutlineColor: WidgetStateProperty.resolveWith((states) =>
                    states.contains(WidgetState.selected)
                        ? Colors.transparent
                        : const Color(0xFFB9AE98)),
                trackColor: WidgetStateProperty.resolveWith((states) =>
                    states.contains(WidgetState.selected) ? _green : _sand),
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
class _SearchSelect extends StatefulWidget {
  const _SearchSelect({
    required this.hintText,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final String hintText;
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  State<_SearchSelect> createState() => _SearchSelectState();
}

class _SearchSelectState extends State<_SearchSelect> {
  TextEditingController? _field;
  FocusNode? _focus;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Autocomplete<String>(
          optionsBuilder: (value) {
            final q = value.text.trim().toLowerCase();
            return widget.options
                .where((o) =>
                    !widget.selected.contains(o) &&
                    (q.isEmpty || o.toLowerCase().contains(q)))
                .take(8);
          },
          onSelected: (choice) {
            widget.onChanged({...widget.selected, choice});
            // Champ vidé et liste fermée : le choix apparaît en pastille
            // juste en dessous, sans être caché par la liste.
            _field?.clear();
            _focus?.unfocus();
          },
          optionsViewBuilder: (context, onSelected, options) =>
              _OptionsList(options: options.toList(), onSelected: onSelected),
          fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
            _field = controller;
            _focus = focusNode;
            return TextField(
              controller: controller,
              focusNode: focusNode,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: widget.hintText,
                hintStyle: TextStyle(fontSize: 14, color: Colors.grey[500]),
                prefixIcon:
                    const Icon(Icons.search_rounded, size: 18, color: _muted),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFD9CFBB)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: _green, width: 1.5),
                ),
              ),
            );
          },
        ),
        if (widget.selected.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final value in widget.selected)
                _RemovableChip(
                  label: value,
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

/// Liste déroulante de la recherche : carte blanche arrondie, l'option
/// mise en avant au clavier est surlignée.
class _OptionsList extends StatelessWidget {
  const _OptionsList({required this.options, required this.onSelected});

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

/// Choix fait, avec une croix pour le retirer.
class _RemovableChip extends StatelessWidget {
  const _RemovableChip({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: 'Retirer $label',
      excludeSemantics: true,
      child: Material(
        color: const Color(0xFFE3EEE0),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onRemove,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF24502F),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.close_rounded,
                    size: 14, color: Color(0xFF24502F)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
