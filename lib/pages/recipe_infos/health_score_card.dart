import 'package:flutter/material.dart';

import '../../services/nutrition_calculator.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import 'score_card.dart';

/// Score santé : la note et les calories. Déplié : les valeurs nutritionnelles
/// pour 100 g et par portion.
class HealthScoreCard extends StatelessWidget {
  const HealthScoreCard({super.key, this.nutrition, this.portions});

  /// `null` si trop d'ingrédients sont inconnus.
  final RecipeNutrition? nutrition;

  /// Nombre de portions, si la recette le donne.
  final int? portions;

  @override
  Widget build(BuildContext context) {
    final (n, portions) = (nutrition, this.portions);
    const icon = Icons.favorite_outline_rounded;
    const title = 'Score santé';
    if (n == null) {
      return const ScoreCard(
          icon: icon, title: title, subtitle: 'Estimation indisponible');
    }
    final grade = n.grade;
    final portion =
        portions != null && portions > 0 ? n.perPortion(portions) : null;
    return ScoreCard(
      icon: icon,
      title: title,
      subtitle: '${grade.label} · méthode Nutri-Score',
      value: '${(portion ?? n.per100g).kcal.round()} kcal',
      unit: portion != null ? 'par portion' : 'pour 100 g',
      grade: (letter: grade.letter, color: grade.color),
      details: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _NutritionTable(per100g: n.per100g, portion: portion),
          const SizedBox(height: AppSpacing.m),
          Text(
            'Estimation à partir des ingrédients crus (table Ciqual de '
            "l'ANSES), avec la méthode de calcul du Nutri-Score 2023. "
            "Ce n'est pas le logo officiel, et pas un conseil médical.",
            style: AppTextStyles.detail,
          ),
        ],
      ),
    );
  }
}

class _NutritionTable extends StatelessWidget {
  const _NutritionTable({required this.per100g, required this.portion});

  final NutritionFacts per100g;
  final NutritionFacts? portion;

  @override
  Widget build(BuildContext context) {
    return Table(
      columnWidths: const {0: FlexColumnWidth(2)},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        _row(
            '',
            [
              'Pour 100 g',
              if (portion != null) 'Par portion',
            ],
            AppTextStyles.detail),
        _values('Énergie', (f) => f.kcal,
            unit: 'kcal', decimals: 0, style: AppTextStyles.label),
        _values('Protéines', (f) => f.proteins),
        _values('Glucides', (f) => f.carbs),
        _values('dont sucres', (f) => f.sugars, sub: true),
        _values('Lipides', (f) => f.fat),
        _values('dont acides gras saturés', (f) => f.saturatedFat, sub: true),
        _values('Fibres', (f) => f.fiber),
        _values('Sel', (f) => f.salt, decimals: 2),
      ],
    );
  }

  /// [sub] : détail de la ligne du dessus, en retrait.
  TableRow _values(String label, double Function(NutritionFacts) value,
      {String unit = 'g',
      int decimals = 1,
      bool sub = false,
      TextStyle? style}) {
    String cell(NutritionFacts facts) =>
        '${value(facts).toStringAsFixed(decimals).replaceAll('.', ',')} $unit';
    return _row(
        label,
        [cell(per100g), if (portion case final portion?) cell(portion)],
        style ??
            (sub
                ? AppTextStyles.detail
                : AppTextStyles.detail.copyWith(color: AppColors.text)),
        indent: sub ? AppSpacing.m : 0);
  }

  TableRow _row(String label, List<String> cells, TextStyle style,
      {double indent = 0}) {
    return TableRow(children: [
      Padding(
        padding: EdgeInsets.fromLTRB(
            indent, AppSpacing.xs, AppSpacing.s, AppSpacing.xs),
        child: Text(label, style: style),
      ),
      for (final cell in cells)
        Text(cell, style: style, textAlign: TextAlign.right),
    ]);
  }
}
