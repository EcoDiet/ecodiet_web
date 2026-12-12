import 'package:flutter/material.dart';

import '../utils/app_style.dart';

/// Titre d'une partie de page, avec son action à droite s'il y en a une.
///
/// Même hauteur avec ou sans action : deux parties côte à côte restent
/// alignées.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.touchTarget),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: AppTextStyles.sectionTitle),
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
