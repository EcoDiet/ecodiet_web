import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_card.dart';
import '../../widgets/recipe/health_badge.dart' show GradeDot;

/// Carte d'un score de la recette : icône, titre, explication, valeur et note.
/// Un appui sur l'en-tête déplie [details], s'il y en a.
class ScoreCard extends StatefulWidget {
  const ScoreCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.value,
    this.unit,
    this.grade,
    this.preview,
    this.details,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  /// « 1,1 kg CO2e » et, dessous, « par kg de plat ».
  final String? value;
  final String? unit;

  /// Lettre de A à E et sa couleur.
  final ({String letter, Color color})? grade;

  /// Toujours visible sous l'en-tête ; `open` dit si la carte est dépliée,
  /// `expand` la déplie.
  final Widget Function(bool open, VoidCallback expand)? preview;
  final WidgetBuilder? details;

  @override
  State<ScoreCard> createState() => _ScoreCardState();
}

class _ScoreCardState extends State<ScoreCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final (details, preview) = (widget.details, widget.preview);
    const side = EdgeInsets.fromLTRB(AppSpacing.l, 0, AppSpacing.l, 0);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (details == null)
            _header()
          else
            Semantics(
              button: true,
              expanded: _open,
              child: InkWell(
                onTap: () => setState(() => _open = !_open),
                child: _header(),
              ),
            ),
          if (preview != null)
            Padding(
              padding: side.copyWith(bottom: AppSpacing.l),
              child: preview(_open, () => setState(() => _open = true)),
            ),
          if (details != null && _open)
            Padding(
              padding: side.copyWith(bottom: AppSpacing.l),
              child: details(context),
            ),
        ],
      ),
    );
  }

  /// Largeur de carte sous laquelle la valeur passe sous le titre, pour un
  /// texte de taille normale.
  static const double _wideHeader = 350;
  static const double _valueWidth = 130;

  Widget _header() {
    return LayoutBuilder(
      builder: (context, constraints) => _headerRow(
          valueBelow: constraints.maxWidth <
              MediaQuery.textScalerOf(context).scale(_wideHeader)),
    );
  }

  Widget _headerRow({required bool valueBelow}) {
    final value = _value(valueBelow ? TextAlign.start : TextAlign.end);
    final title =
        ScoreCardTitle(title: widget.title, subtitle: widget.subtitle);
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.l),
      child: Row(
        children: [
          Icon(widget.icon, color: AppColors.green, size: AppSizes.icon),
          const SizedBox(width: AppSpacing.m),
          Expanded(
            child: value == null || !valueBelow
                ? title
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [title, value],
                  ),
          ),
          if (value != null && !valueBelow) ...[
            const SizedBox(width: AppSpacing.s),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _valueWidth),
              child: value,
            ),
          ],
          if (widget.grade case (:final letter, :final color)) ...[
            const SizedBox(width: AppSpacing.s),
            Semantics(
              label: 'Classe $letter',
              excludeSemantics: true,
              child: GradeDot(letter: letter, color: color),
            ),
          ],
          if (widget.details != null)
            Icon(_open ? Icons.expand_less : Icons.expand_more,
                size: AppSizes.icon, color: AppColors.muted),
        ],
      ),
    );
  }

  Widget? _value(TextAlign align) {
    final value = widget.value;
    if (value == null) return null;
    return Column(
      crossAxisAlignment: align == TextAlign.end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(value,
            textAlign: align,
            style: AppTextStyles.bodyStrong.copyWith(color: AppColors.green)),
        if (widget.unit case final unit?)
          Text(unit, textAlign: align, style: AppTextStyles.detail),
      ],
    );
  }
}

/// Titre d'une carte de score et son explication dessous.
class ScoreCardTitle extends StatelessWidget {
  const ScoreCardTitle(
      {super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTextStyles.bodyStrong),
        Text(subtitle, style: AppTextStyles.detail),
      ],
    );
  }
}
