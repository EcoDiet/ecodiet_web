import 'package:flutter/material.dart';

import '../../services/micronutrients.dart';
import '../../services/nutrition_calculator.dart';
import '../../utils/app_colors.dart';

const _green = AppColors.green;
const _lightGreen = AppColors.lightGreen;
const _dark = AppColors.text;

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

/// Vitamines et minéraux sur la fiche recette : les repères « riche en » et
/// « source de », puis, en dépliant, ce qu'apporte une portion (ou 100 g)
/// par rapport aux besoins de référence d'un adulte.
class MicronutrientCard extends StatefulWidget {
  const MicronutrientCard({super.key, this.nutrition, this.portions});

  /// `null` si trop d'ingrédients sont inconnus.
  final RecipeNutrition? nutrition;

  /// Nombre de portions, si la recette le donne.
  final int? portions;

  @override
  State<MicronutrientCard> createState() => _MicronutrientCardState();
}

class _MicronutrientCardState extends State<MicronutrientCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final n = widget.nutrition;
    final micro = n?.micro100g ?? const <Micronutrient, double>{};
    final highlights = n?.microHighlights ?? const <MicronutrientHighlight>[];
    final available = micro.isNotEmpty;
    final subtitle = !available
        ? 'Estimation indisponible'
        : highlights.isEmpty
            ? 'Aucun apport notable pour 100 g'
            : highlights.length == 1
                ? '1 apport notable pour 100 g'
                : '${highlights.length} apports notables pour 100 g';
    final shown =
        _open ? highlights : highlights.take(_visibleHighlights).toList();
    final hidden = highlights.length - shown.length;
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
            onTap: available ? () => setState(() => _open = !_open) : null,
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _green.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child:
                      const Icon(Icons.spa_outlined, color: _green, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Vitamines et minéraux',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _dark)),
                      Text(subtitle,
                          style:
                              TextStyle(fontSize: 12, color: Colors.grey[700])),
                    ],
                  ),
                ),
                if (available)
                  Icon(_open ? Icons.expand_less : Icons.expand_more,
                      color: Colors.grey[600]),
              ],
            ),
          ),
          if (shown.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final h in shown) _HighlightChip(h),
                if (hidden > 0)
                  ActionChip(
                    label: Text('+ $hidden'),
                    labelStyle: const TextStyle(fontSize: 12, color: _green),
                    visualDensity: VisualDensity.compact,
                    side: BorderSide(color: _green.withValues(alpha: 0.3)),
                    backgroundColor: Colors.white,
                    onPressed: () => setState(() => _open = true),
                  ),
              ],
            ),
          ],
          if (available && _open) ...[
            const SizedBox(height: 14),
            _details(n!),
          ],
        ],
      ),
    );
  }

  Widget _details(RecipeNutrition n) {
    final portions = widget.portions;
    final perPortion = portions != null && portions > 0;
    final values = perPortion ? n.microPerPortion(portions) : n.micro100g;
    final rows = values.entries.toList()
      ..sort((a, b) =>
          b.key.percentOf(b.value).compareTo(a.key.percentOf(a.value)));
    final missing = [
      for (final m in Micronutrient.values)
        if (!values.containsKey(m)) m.label,
    ];
    final note = TextStyle(fontSize: 11, color: Colors.grey[600], height: 1.35);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          perPortion
              ? 'Une portion apporte, en part des besoins quotidiens :'
              : '100 g apportent, en part des besoins quotidiens :',
          style: const TextStyle(fontSize: 13, color: _dark),
        ),
        const SizedBox(height: 8),
        for (final e in rows) _NutrientRow(e.key, e.value, n.micro100g[e.key]!),
        if (missing.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text('Pas assez de données pour : ${missing.join(', ')}.',
              style: note),
        ],
        const SizedBox(height: 8),
        Text(
          'Besoins quotidiens : valeurs de référence (VNR) d\'un adulte, '
          'règlement européen n° 1169/2011. « Riche en » : au moins 30 % de la '
          'VNR pour 100 g ; « source de » : au moins 15 % (règlement '
          'n° 1924/2006). Estimation à partir des ingrédients crus (table '
          'Ciqual de l\'ANSES) ; une valeur que Ciqual n\'a pas mesurée vient '
          'd\'un aliment proche (tomme de Savoie pour une tomme de vache, par '
          'exemple). La cuisson en détruit une partie, surtout la vitamine C '
          'et les vitamines B. Pas un conseil médical.',
          style: note,
        ),
      ],
    );
  }
}

class _HighlightChip extends StatelessWidget {
  const _HighlightChip(this.highlight);
  final MicronutrientHighlight highlight;

  @override
  Widget build(BuildContext context) {
    final rich = highlight.level == MicronutrientLevel.rich;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: rich ? _green : _green.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: rich ? null : Border.all(color: _green.withValues(alpha: 0.3)),
      ),
      child: Text(
        highlight.text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: rich ? Colors.white : _green,
        ),
      ),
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
    final level = MicronutrientLevel.of(nutrient, per100g);
    final color = switch (level) {
      MicronutrientLevel.rich => _green,
      MicronutrientLevel.source => _lightGreen,
      null => Colors.grey[400]!,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: nutrient.title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, color: _dark),
                    ),
                    TextSpan(
                      text: '  ${nutrient.role}',
                      style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                    ),
                  ]),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${formatMicroAmount(amount)} ${nutrient.unit} · '
                '${formatPercent(percent)}',
                style: const TextStyle(fontSize: 12, color: _dark),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (percent / 100).clamp(0, 1).toDouble(),
              minHeight: 6,
              color: color,
              backgroundColor: const Color(0xFFEDEFEA),
            ),
          ),
        ],
      ),
    );
  }
}
