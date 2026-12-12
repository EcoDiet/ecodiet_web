import 'package:flutter/material.dart';

import '../utils/app_style.dart';
import 'app_pill.dart';

/// Titre d'une partie de page, avec le nombre d'éléments ([count]) à côté et
/// son action à droite, s'il y en a.
///
/// Même hauteur avec ou sans action : deux parties côte à côte restent
/// alignées.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.count, this.action});

  final String title;
  final int? count;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.touchTarget),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text(title, style: AppTextStyles.sectionTitle),
                  ),
                ),
                if (count case final count?) ...[
                  const SizedBox(width: AppSpacing.s),
                  AppPill(label: '$count'),
                ],
              ],
            ),
          ),
          if (action case final action?) ...[
            const SizedBox(width: AppSpacing.s),
            action,
          ],
        ],
      ),
    );
  }
}
