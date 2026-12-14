import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../app_pill.dart';
import '../section_title.dart';

/// Chiffres clés côte à côte : icône, valeur et libellé.
class RecipeFacts extends StatelessWidget {
  const RecipeFacts(this.facts, {super.key});

  final List<(IconData icon, String label, String value)> facts;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        children: [
          for (final (i, (icon, label, value)) in facts.indexed) ...[
            if (i > 0)
              const VerticalDivider(
                  width: AppSpacing.l,
                  thickness: 1,
                  color: AppColors.cardDivider),
            Expanded(
              // Lus ensemble : « 45 min, Temps ».
              child: MergeSemantics(
                child: Column(
                  children: [
                    Icon(icon, color: AppColors.green, size: AppSizes.icon),
                    const SizedBox(height: AppSpacing.xs),
                    _line(value, AppTextStyles.bodyStrong),
                    _line(label, AppTextStyles.detail),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Sur une seule ligne, rétrécie s'il le faut : un mot ne se coupe pas.
  Widget _line(String text, TextStyle style) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: style));
}

/// Liste titrée, avec son nombre d'éléments : puces, ou numéros des étapes.
class RecipeItemList extends StatelessWidget {
  const RecipeItemList(this.title, this.items,
      {super.key, this.numbered = false});

  final String title;
  final List<String> items;
  final bool numbered;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(title, count: items.length),
        // Un tableau : les textes s'alignent, quel que soit le numéro.
        Table(
          columnWidths: const {
            0: IntrinsicColumnWidth(),
            1: FlexColumnWidth(),
          },
          children: [
            for (final (i, item) in items.indexed)
              TableRow(children: [
                _cell(Center(
                  child: numbered
                      ? AppPill.strong(label: '${i + 1}')
                      : ExcludeSemantics(child: _bullet()),
                )),
                _cell(
                  Padding(
                    padding: const EdgeInsets.only(left: AppSpacing.m),
                    child: Text(item, style: AppTextStyles.body),
                  ),
                ),
              ]),
          ],
        ),
      ],
    );
  }

  Widget _cell(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: child);

  /// Centrée sur la première ligne du texte, même agrandi.
  Widget _bullet() {
    return Text.rich(
      const TextSpan(children: [
        TextSpan(text: '​'),
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Icon(Icons.circle, size: 8, color: AppColors.green),
        ),
      ]),
      style: AppTextStyles.body,
    );
  }
}
