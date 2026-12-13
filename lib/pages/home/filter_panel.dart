import 'package:flutter/material.dart';

import '../../models/recipe_filters.dart';
import '../../rules/carbon_calculator.dart';
import '../../rules/goal_fit.dart';
import '../../rules/nutrition_calculator.dart';
import '../../rules/recipe_filtering.dart' show isDietLabel;
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/text_labels.dart' show countLabel;
import '../../widgets/app_button.dart';
import '../../widgets/app_pill.dart';
import '../../widgets/choice_widgets.dart';
import 'filter_choices.dart';

/// « A », « A ou B », « A à C » : notes au plus égales à la lettre d'indice
/// [index] (0 pour A).
String gradeRangeLabel(int index) =>
    const ['A', 'A ou B', 'A à C', 'A à D', 'A à E'][index];

/// « ★ 4 et plus ».
String minRatingLabel(double rating) =>
    '★ ${rating.toStringAsFixed(rating == rating.roundToDouble() ? 0 : 1).replaceAll('.', ',')} et plus';

/// « Voir 42 recettes », « Voir 1 recette », « Aucune recette ».
String showRecipesLabel(int count) =>
    count == 0 ? 'Aucune recette' : 'Voir ${countLabel(count, 'recette')}';

/// Tranches de temps proposées : (libellé, minimum, maximum) en minutes.
const _timeRanges = <(String, int?, int?)>[
  ('Tous', null, null),
  ('< 30 min', null, 29),
  ('30–60', 30, 60),
  ('1–2 h', 61, 120),
  ('> 2 h', 121, null),
];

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

  static const double _side = 20;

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
    const line = Divider(height: 1, color: AppColors.cardDivider);
    final sections = <Widget>[
      _section('Temps', [_timeSelector()]),
      _dishSection(),
      _section('Ingrédients', [
        SearchSelect(
          hint: 'Ajouter un ingrédient…',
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
        line,
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.zero,
            itemCount: sections.length,
            separatorBuilder: (_, __) => line,
            itemBuilder: (_, i) => sections[i],
          ),
        ),
        line,
        Padding(
          padding: const EdgeInsets.all(AppSpacing.m),
          child: Row(
            children: [
              AppButton.quiet(
                label: 'Tout effacer',
                onPressed: _draft.activeCount == 0
                    ? null
                    : () => _update(_draft.reset),
              ),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: AppButton.primary(
                  label: showRecipesLabel(widget.countFor(_draft)),
                  onPressed: _apply,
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
    final plural = active > 1 ? 's' : '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
          _side, AppSpacing.m, AppSpacing.s, AppSpacing.m),
      child: Row(
        children: [
          Semantics(
            header: true,
            child: Text('Filtres', style: AppTextStyles.largeTitle),
          ),
          if (active > 0) ...[
            const SizedBox(width: AppSpacing.s),
            Semantics(
              label: '$active filtre$plural choisi$plural',
              excludeSemantics: true,
              child: AppPill(icon: Icons.tune_rounded, label: '$active'),
            ),
          ],
          const Spacer(),
          AppIconButton(
            icon: Icons.close_rounded,
            tooltip: 'Fermer',
            onPressed: widget.onClose,
          ),
        ],
      ),
    );
  }

  /// Titre puis contenu ; les sections sont séparées par un trait.
  Widget _section(String title, List<Widget> children) {
    return Padding(
      padding:
          const EdgeInsets.symmetric(horizontal: _side, vertical: AppSpacing.l),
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
        padding: EdgeInsets.only(top: top, bottom: AppSpacing.s),
        child: Text(text, style: AppTextStyles.bodyStrong),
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
    final types = widget.dietOptions.where((o) => !isDietLabel(o)).toList();
    final diets = widget.dietOptions.where(isDietLabel).toList();
    return _section('Type de plat', [
      _toggleChips(types, _draft.diets),
      if (diets.isNotEmpty) ...[
        _title('Régime', top: AppSpacing.l),
        _toggleChips(diets, _draft.diets),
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
      _title('Score santé', top: AppSpacing.l),
      Segmented<HealthGrade?>(
        options: grades(HealthGrade.values),
        selected: _draft.maxHealthGrade,
        onChanged: (v) => _update(() => _draft.maxHealthGrade = v),
      ),
      Padding(
        padding: const EdgeInsets.only(top: AppSpacing.s),
        child: Text(
          'Les recettes sans estimation sont écartées par ces deux filtres.',
          style: AppTextStyles.detail,
        ),
      ),
      _title('Note des membres', top: AppSpacing.l),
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
      padding: const EdgeInsets.fromLTRB(
          _side, AppSpacing.s, AppSpacing.m, AppSpacing.s),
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
            padding: const EdgeInsets.symmetric(
                horizontal: _side, vertical: AppSpacing.l),
            child: Row(
              children: [
                Text('Ustensiles', style: AppTextStyles.bodyStrong),
                if (count > 0)
                  Text('  ·  $count',
                      style: AppTextStyles.bodyStrong
                          .copyWith(color: AppColors.green)),
                const Spacer(),
                Icon(
                  _utensilsOpen ? Icons.expand_less : Icons.expand_more,
                  color: AppColors.muted,
                  semanticLabel: _utensilsOpen ? 'Replier' : 'Déplier',
                ),
              ],
            ),
          ),
        ),
        if (_utensilsOpen)
          Padding(
            padding: const EdgeInsets.fromLTRB(_side, 0, _side, AppSpacing.l),
            child: SearchSelect(
              hint: 'Four, poêle, casserole…',
              options: widget.utensilOptions,
              selected: _draft.utensils,
              onChanged: (values) => _update(() => _draft.utensils = values),
            ),
          ),
      ],
    );
  }
}
