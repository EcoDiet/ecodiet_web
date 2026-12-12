import 'package:flutter/material.dart';

import '../../utils/app_style.dart';
import '../../utils/text_labels.dart' show preferencesUnavailableMessage;
import '../../widgets/app_list_card.dart';
import '../../widgets/section_title.dart';
import 'profile_controller.dart' show PreferenceRow;

/// « Mes préférences » : régime et allergies, les lignes [extra] (objectif,
/// goûts), puis la déconnexion.
class PreferencesSection extends StatelessWidget {
  const PreferencesSection({
    super.key,
    required this.preferences,
    required this.unavailable,
    required this.onEdit,
    required this.onLogout,
    this.extra = const [],
  });

  final List<PreferenceRow> preferences;

  /// Vrai si les préférences n'ont pas pu être lues : la section le dit.
  final bool unavailable;
  final VoidCallback onEdit;
  final VoidCallback onLogout;
  final List<Widget> extra;

  static IconData _icon(String label) => switch (label) {
        'Régime' => Icons.restaurant_outlined,
        'Allergènes' => Icons.warning_amber_outlined,
        _ => Icons.tune,
      };

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final preference in preferences)
        AppListRow(
          icon: _icon(preference.label),
          title: preference.label,
          subtitle: preference.value,
          onTap: onEdit,
        ),
      ...extra,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Mes préférences'),
        const SizedBox(height: AppSpacing.m),
        if (unavailable) ...[
          Text(preferencesUnavailableMessage, style: AppTextStyles.detail),
          const SizedBox(height: AppSpacing.m),
        ],
        if (rows.isNotEmpty) ...[
          AppListCard(children: rows),
          const SizedBox(height: AppSpacing.m),
        ],
        AppListCard(children: [
          AppListRow(
            icon: Icons.logout_rounded,
            title: 'Déconnexion',
            danger: true,
            onTap: onLogout,
          ),
        ]),
      ],
    );
  }
}
