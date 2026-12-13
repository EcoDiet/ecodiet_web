import 'package:flutter/material.dart';

import '../../services/review_service.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/confirm_delete.dart';

/// Confirmation avant de supprimer un commentaire, le sien ([mine]) ou celui
/// d'un autre sur sa recette ; `true` si la personne confirme.
Future<bool> confirmDeleteComment(BuildContext context, RecipeComment comment,
    {required bool mine}) {
  return confirmDelete(
    context,
    title: 'Supprimer le commentaire ?',
    message: mine
        ? 'Ton commentaire sera supprimé définitivement.'
        : 'Le commentaire de @${comment.authorPseudo} sera supprimé '
            'définitivement de ta recette.',
  );
}

/// Motif du signalement d'un commentaire, ou `null` si la personne annule.
Future<ReportReason?> askReportReason(
    BuildContext context, RecipeComment comment) {
  return showDialog<ReportReason>(
    context: context,
    builder: (_) => _ReportDialog(pseudo: comment.authorPseudo),
  );
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog({required this.pseudo});
  final String pseudo;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  ReportReason? _reason;

  @override
  Widget build(BuildContext context) {
    final reason = _reason;
    return AppDialog(
      title: 'Signaler ce commentaire',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pourquoi signales-tu le commentaire de @${widget.pseudo} ?'),
          const SizedBox(height: AppSpacing.s),
          RadioGroup<ReportReason>(
            groupValue: reason,
            onChanged: (r) => setState(() => _reason = r),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final r in ReportReason.values)
                  RadioListTile<ReportReason>(
                    value: r,
                    title: Text(r.label, style: AppTextStyles.body),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        AppButton.quiet(
            label: 'Annuler', onPressed: () => Navigator.pop(context)),
        AppButton.primary(
            label: 'Signaler',
            onPressed:
                reason == null ? null : () => Navigator.pop(context, reason)),
      ],
    );
  }
}
