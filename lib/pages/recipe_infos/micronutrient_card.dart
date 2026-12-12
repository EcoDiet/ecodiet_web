import 'package:flutter/material.dart';

import '../../services/micronutrients.dart';
import '../../services/nutrition_calculator.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_pill.dart';
import 'score_card.dart';

/// Nombre de repères visibles avant de déplier la carte.
const _visibleHighlights = 6;

/// « 3,2 » ou « 320 » : assez de chiffres pour lire la valeur, à la française.
String formatMicroAmount(double value) {
  if (value <= 0) return '0';
  if (value < 0.01) return '< 0,01';
  final decimals = value >= 10
      ? 0
      : value >= 1
          ? 1
          : 2;
  return value.toStringAsFixed(decimals).replaceAll('.', ',');
}

/// « 23 % », « < 1 % ».
String formatPercent(double percent) =>
    percent > 0 && percent < 1 ? '< 1 %' : '${percent.round()} %';

/// Vitamines et minéraux : les repères « riche en » et « source de ». Déplié :
/// ce qu'apporte une portion (ou 100 g) par rapport aux besoins de référence
/// d'un adulte.
class MicronutrientCard extends StatelessWidget {
  const MicronutrientCard({super.key, this.nutrition, this.portions});

  /// `null` si trop d'ingrédients sont inconnus.
  final RecipeNutrition? nutrition;

  /// Nombre de portions, si la recette le donne.
  final int? portions;

  @override
  Widget build(BuildContext context) {
    final n = nutrition;
    final available = n != null && n.micro100g.isNotEmpty;
    final highlights = n?.microHighlights ?? const <MicronutrientHighlight>[];
    return ScoreCard(
      icon: Icons.spa_outlined,
      title: 'Vitamines et minéraux',
      subtitle: !available
          ? 'Estimation indisponible'
          : switch (highlights.length) {
              0 => 'Aucun apport notable pour 100 g',
              1 => '1 apport notable pour 100 g',
              final count => '$count apports notables pour 100 g',
            },
      preview: highlights.isEmpty
          ? null
          : (open, expand) => _highlights(highlights, open, expand),
      details: available ? (_) => _Details(n, portions) : null,
    );
  }

  Widget _highlights(
      List<MicronutrientHighlight> highlights, bool open, VoidCallback expand) {
    final shown = open ? highlights : highlights.take(_visibleHighlights);
    final hidden = highlights.length - shown.length;
    return Wrap(
      spacing: AppSpacing.s,
      runSpacing: AppSpacing.s,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final h in shown)
          h.level == MicronutrientLevel.rich
              ? AppPill.strong(label: h.text)
              : AppPill(label: h.text),
        if (hidden > 0) AppButton.quiet(label: '+ $hidden', onPressed: expand),
      ],
    );
  }
}

class _Details extends StatelessWidget {
  const _Details(this.nutrition, this.portions);

  final RecipeNutrition nutrition;
  final int? portions;

  @override
  Widget build(BuildContext context) {
    final (n, portions) = (nutrition, this.portions);
    final perPortion = portions != null && portions > 0;
    final values = perPortion ? n.microPerPortion(portions) : n.micro100g;
    final rows = values.entries.toList()
      ..sort((a, b) =>
          b.key.percentOf(b.value).compareTo(a.key.percentOf(a.value)));
    final missing = [
      for (final m in Micronutrient.values)
        if (!values.containsKey(m)) m.label,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          perPortion
              ? 'Une portion apporte, en part des besoins quotidiens :'
              : '100 g apportent, en part des besoins quotidiens :',
          style: AppTextStyles.label,
        ),
        const SizedBox(height: AppSpacing.m),
        for (final e in rows) _NutrientRow(e.key, e.value, n.micro100g[e.key]!),
        if (missing.isNotEmpty) ...[
          Text('Pas assez de données pour : ${missing.join(', ')}.',
              style: AppTextStyles.detail),
          const SizedBox(height: AppSpacing.s),
        ],
        Text(
          'Besoins quotidiens : valeurs de référence (VNR) d\'un adulte, '
          'règlement européen n° 1169/2011. « Riche en » : au moins 30 % de la '
          'VNR pour 100 g ; « source de » : au moins 15 % (règlement '
          'n° 1924/2006). Estimation à partir des ingrédients crus (table '
          'Ciqual de l\'ANSES) ; une valeur que Ciqual n\'a pas mesurée vient '
          'd\'un aliment proche (tomme de Savoie pour une tomme de vache, par '
          'exemple). La cuisson en détruit une partie, surtout la vitamine C '
          'et les vitamines B. Pas un conseil médical.',
          style: AppTextStyles.detail,
        ),
      ],
    );
  }
}

/// Une ligne : nom, rôle, quantité, et une barre de la part des besoins.
class _NutrientRow extends StatelessWidget {
  const _NutrientRow(this.nutrient, this.amount, this.per100g);
  final Micronutrient nutrient;

  /// Quantité affichée (portion ou 100 g).
  final double amount;

  /// Quantité pour 100 g, qui décide de la couleur (repère européen).
  final double per100g;

  @override
  Widget build(BuildContext context) {
    final percent = nutrient.percentOf(amount);
    final color = switch (MicronutrientLevel.of(nutrient, per100g)) {
      MicronutrientLevel.rich => AppColors.green,
      MicronutrientLevel.source => AppColors.lightGreen,
      null => AppColors.fieldBorder,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: nutrient.title, style: AppTextStyles.label),
                  TextSpan(
                      text: '  ${nutrient.role}', style: AppTextStyles.detail),
                ])),
              ),
              const SizedBox(width: AppSpacing.s),
              Text(
                '${formatMicroAmount(amount)} ${nutrient.unit} · '
                '${formatPercent(percent)}',
                style: AppTextStyles.detail.copyWith(color: AppColors.text),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: AppRadius.bar,
            child: LinearProgressIndicator(
              value: (percent / 100).clamp(0, 1).toDouble(),
              minHeight: AppSizes.bar,
              color: color,
              backgroundColor: AppColors.sand,
            ),
          ),
        ],
      ),
    );
  }
}
