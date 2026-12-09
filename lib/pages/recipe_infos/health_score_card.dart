import 'package:flutter/material.dart';

import '../../services/nutrition_calculator.dart';
import '../../widgets/health_badge.dart';

const _green = Color(0xFF2F6B3F);
const _dark = Color(0xFF1F2E1F);

/// « 12,5 » : nombre à la française.
String _fr(double value, {int decimals = 1}) =>
    value.toStringAsFixed(decimals).replaceAll('.', ',');

/// Score santé sur la fiche recette : la note, puis, en dépliant, les valeurs
/// nutritionnelles pour 100 g et par portion, et le détail du calcul.
class HealthScoreCard extends StatefulWidget {
  const HealthScoreCard({super.key, this.nutrition, this.portions});

  /// `null` si trop d'ingrédients sont inconnus.
  final RecipeNutrition? nutrition;

  /// Nombre de portions, si la recette le donne.
  final int? portions;

  @override
  State<HealthScoreCard> createState() => _HealthScoreCardState();
}

class _HealthScoreCardState extends State<HealthScoreCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final n = widget.nutrition;
    final portions = widget.portions;
    final grade = n?.grade;
    final portion = n != null && portions != null && portions > 0
        ? n.perPortion(portions)
        : null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: n == null ? null : () => setState(() => _open = !_open),
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _green.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.favorite_outline_rounded,
                      color: _green, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Score santé',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _dark)),
                      Text(
                        grade == null
                            ? 'Estimation indisponible'
                            : '${grade.label} · méthode Nutri-Score',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                    ],
                  ),
                ),
                if (n != null) ...[
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${(portion ?? n.per100g).kcal.round()} kcal',
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: _green),
                      ),
                      Text(portion != null ? 'par portion' : 'pour 100 g',
                          style:
                              TextStyle(fontSize: 12, color: Colors.grey[700])),
                    ],
                  ),
                  const SizedBox(width: 10),
                  GradeDot(letter: grade!.letter, color: grade.color),
                  Icon(_open ? Icons.expand_less : Icons.expand_more,
                      color: Colors.grey[600]),
                ],
              ],
            ),
          ),
          if (n != null && _open) ...[
            const SizedBox(height: 12),
            _table(n.per100g, portion),
            const SizedBox(height: 10),
            Text(
              'Fruits, légumes et légumineuses : '
              '${n.fruitVegPercent.round()} % de la recette.',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 6),
            _explanation(n.score),
            const SizedBox(height: 8),
            Text(
              'Estimation à partir des ingrédients crus (table Ciqual de '
              "l'ANSES), avec la méthode de calcul du Nutri-Score 2023. "
              "Ce n'est pas le logo officiel, et pas un conseil médical.",
              style: TextStyle(fontSize: 11, color: Colors.grey[600]),
            ),
          ],
        ],
      ),
    );
  }

  Widget _table(NutritionFacts per100g, NutritionFacts? portion) {
    TableRow row(String label, double Function(NutritionFacts) value,
        {String unit = 'g', int decimals = 1, bool sub = false, bool head = false}) {
      final style = TextStyle(
        fontSize: 13,
        fontWeight: head ? FontWeight.w600 : FontWeight.normal,
        color: sub ? Colors.grey[700] : _dark,
      );
      String cell(NutritionFacts f) =>
          '${_fr(value(f), decimals: decimals)} $unit';
      return TableRow(children: [
        Padding(
          padding: EdgeInsets.fromLTRB(sub ? 12 : 0, 3, 8, 3),
          child: Text(label, style: style),
        ),
        Text(cell(per100g), style: style, textAlign: TextAlign.right),
        if (portion != null)
          Text(cell(portion), style: style, textAlign: TextAlign.right),
      ]);
    }

    final header = TextStyle(fontSize: 12, color: Colors.grey[700]);
    return Table(
      columnWidths: const {0: FlexColumnWidth(2)},
      children: [
        TableRow(children: [
          const SizedBox(),
          Text('Pour 100 g', style: header, textAlign: TextAlign.right),
          if (portion != null)
            Text('Par portion', style: header, textAlign: TextAlign.right),
        ]),
        row('Énergie', (f) => f.kcal, unit: 'kcal', decimals: 0, head: true),
        row('Protéines', (f) => f.proteins),
        row('Glucides', (f) => f.carbs),
        row('dont sucres', (f) => f.sugars, sub: true),
        row('Lipides', (f) => f.fat),
        row('dont acides gras saturés', (f) => f.saturatedFat, sub: true),
        row('Fibres', (f) => f.fiber),
        row('Sel', (f) => f.salt, decimals: 2),
      ],
    );
  }

  Widget _explanation(HealthScore s) {
    final favorable = [
      'fibres ${s.fiberPoints}',
      'fruits et légumes ${s.fruitVegPoints}',
      s.proteinsCounted
          ? 'protéines ${s.proteinPoints}'
          : 'protéines non comptées (plat trop riche)',
    ].join(', ');
    return Text(
      'Calcul : ${s.negativePoints} points à limiter (énergie ${s.energyPoints}, '
      'sucres ${s.sugarPoints}, graisses saturées ${s.saturatedFatPoints}, '
      'sel ${s.saltPoints}) moins ${s.positivePoints} points favorables '
      '($favorable) = ${s.value}. '
      'A jusqu\'à 0, B de 1 à 2, C de 3 à 10, D de 11 à 18, E à partir de 19.',
      style: const TextStyle(fontSize: 13, height: 1.35),
    );
  }
}
