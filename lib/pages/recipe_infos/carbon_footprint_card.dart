import 'package:flutter/material.dart';

import '../../services/carbon_calculator.dart';
import '../../utils/app_style.dart';
import 'score_card.dart';

/// Impact carbone : estimation Agribalyse en kg CO2e par kg de plat, avec sa
/// classe A à E, ou « - » quand trop d'ingrédients sont inconnus. Déplié : le
/// détail par étape (agriculture, transport…).
class CarbonFootprintCard extends StatelessWidget {
  const CarbonFootprintCard({super.key, this.carbon});

  final RecipeCarbon? carbon;

  @override
  Widget build(BuildContext context) {
    final carbon = this.carbon;
    final grade = carbon?.grade;
    return ScoreCard(
      icon: Icons.eco,
      title: 'Impact carbone',
      subtitle: grade == null
          ? 'Estimation indisponible'
          : '${grade.label} · estimation Agribalyse',
      value: carbon?.intensityLabel.replaceAll('/kg', '') ?? '-',
      unit: 'par kg de plat',
      grade: grade == null ? null : (letter: grade.letter, color: grade.color),
      details: carbon == null || carbon.stages.isEmpty
          ? null
          : (_) => _Stages(carbon),
    );
  }
}

/// Barre empilée, puis une ligne par étape : kg CO2e par kg de plat et part
/// du total.
class _Stages extends StatelessWidget {
  const _Stages(this.carbon);

  final RecipeCarbon carbon;

  static String _kg(double v) => v.toStringAsFixed(2).replaceAll('.', ',');

  static String _percent(double share) {
    final p = share * 100;
    return p > 0 && p < 1 ? '< 1 %' : '${p.round()} %';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Détail par étape', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.s),
        ClipRRect(
          borderRadius: AppRadius.bar,
          child: SizedBox(
            height: AppSizes.bar,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final stage in CarbonStage.values)
                  if ((carbon.share(stage) * 1000).round() case final share
                      when share > 0)
                    Expanded(
                        flex: share, child: ColoredBox(color: stage.color)),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s),
        Table(
          columnWidths: const {
            0: FlexColumnWidth(),
            1: IntrinsicColumnWidth(),
            2: IntrinsicColumnWidth(),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [for (final stage in CarbonStage.values) _row(stage)],
        ),
      ],
    );
  }

  TableRow _row(CarbonStage stage) {
    return TableRow(children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Row(
          children: [
            Icon(stage.icon, size: AppSizes.smallIcon, color: stage.color),
            const SizedBox(width: AppSpacing.s),
            Expanded(child: Text(stage.label, style: AppTextStyles.detail)),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
        child: Text('${_kg(carbon.stages[stage.index])} kg',
            textAlign: TextAlign.end, style: AppTextStyles.detail),
      ),
      Text(_percent(carbon.share(stage)),
          textAlign: TextAlign.end, style: AppTextStyles.label),
    ]);
  }
}
