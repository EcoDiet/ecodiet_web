import 'package:flutter/material.dart';

import '../../models/user.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_log.dart';
import '../../utils/app_style.dart';
import '../../utils/text_labels.dart' show notSavedMessage;
import '../../widgets/app_button.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/app_text_field.dart';

final folderColors = <Color, String>{
  Colors.red: 'Rouge',
  Colors.orange: 'Orange',
  Colors.amber: 'Ambre',
  Colors.green: 'Vert',
  Colors.blue: 'Bleu',
  const Color(0xFF87CEEB): 'Bleu ciel',
  Colors.purple: 'Violet',
  Colors.pink: 'Rose',
};

typedef FolderInput = ({String label, Color color});

/// Saisie du nom et de la couleur d'un dossier (création ou modification).
/// Retourne `null` si l'utilisateur annule ou laisse le nom vide.
///
/// [onSubmit] : enregistre la saisie avant de fermer. S'il renvoie un message,
/// la fenêtre reste ouverte, saisie gardée, et l'affiche.
Future<FolderInput?> showFolderDialog(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initialLabel = '',
  Color initialColor = Colors.blue,
  String? hint,
  Future<String?> Function(FolderInput input)? onSubmit,
}) {
  return showDialog<FolderInput>(
    context: context,
    builder: (_) => _FolderDialog(
      title: title,
      confirmLabel: confirmLabel,
      initialLabel: initialLabel,
      initialColor: initialColor,
      hint: hint,
      onSubmit: onSubmit,
    ),
  );
}

class _FolderDialog extends StatefulWidget {
  const _FolderDialog({
    required this.title,
    required this.confirmLabel,
    required this.initialLabel,
    required this.initialColor,
    required this.hint,
    required this.onSubmit,
  });

  final String title;
  final String confirmLabel;
  final String initialLabel;
  final Color initialColor;
  final String? hint;
  final Future<String?> Function(FolderInput input)? onSubmit;

  @override
  State<_FolderDialog> createState() => _FolderDialogState();
}

class _FolderDialogState extends State<_FolderDialog> {
  late final _label = TextEditingController(text: widget.initialLabel);
  // Comparées par valeur : la couleur relue d'un dossier est une `Color`,
  // celles proposées des `MaterialColor`.
  late int _color = widget.initialColor.toARGB32();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final label = _label.text.trim();
    // Second appui avant que le bouton ne se grise : déjà envoyé.
    if (label.isEmpty || _sending) return;
    final input = (label: label, color: Color(_color));
    if (widget.onSubmit case final onSubmit?) {
      final route = ModalRoute.of(context);
      setState(() {
        _sending = true;
        _error = null;
      });
      final error = await _submit(onSubmit, input);
      // Fenêtre fermée pendant l'envoi : ne pas fermer la page du dessous.
      if (!mounted || route?.isCurrent != true) return;
      if (error != null) {
        return setState(() {
          _sending = false;
          _error = error;
        });
      }
    }
    Navigator.pop(context, input);
  }

  Future<String?> _submit(
      Future<String?> Function(FolderInput) onSubmit, FolderInput input) async {
    try {
      return await onSubmit(input);
    } catch (error, stack) {
      appLog.w('Dossier non enregistré', error: error, stackTrace: stack);
      return notSavedMessage;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: widget.title,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextField(
            controller: _label,
            label: 'Nom du dossier',
            hint: widget.hint,
            autofocus: true,
          ),
          const SizedBox(height: AppSpacing.l),
          Text('Couleur du dossier', style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              for (final MapEntry(key: color, value: name)
                  in folderColors.entries)
                _ColorChoice(
                  color: color,
                  name: name,
                  selected: _color == color.toARGB32(),
                  onTap: () => setState(() => _color = color.toARGB32()),
                ),
            ],
          ),
          if (_error case final error?) ...[
            const SizedBox(height: AppSpacing.m),
            Semantics(
              liveRegion: true,
              child: Text(error,
                  style: AppTextStyles.detail.copyWith(color: AppColors.error)),
            ),
          ],
        ],
      ),
      actions: [
        AppButton.quiet(
            label: 'Annuler', onPressed: () => Navigator.pop(context)),
        AppButton.primary(
            label: widget.confirmLabel, onPressed: _sending ? null : _confirm),
      ],
    );
  }
}

/// Rond de couleur ; coché et cerclé une fois choisi.
class _ColorChoice extends StatelessWidget {
  const _ColorChoice({
    required this.color,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$name${selected ? ', sélectionné' : ''}',
      button: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox.square(
          dimension: AppSizes.touchTarget,
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: selected
                    ? Border.all(color: AppColors.text, width: 3)
                    : null,
              ),
              child: selected
                  ? const Icon(Icons.check,
                      color: Colors.white, size: AppSizes.smallIcon)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Confirmation avant suppression ; `true` si l'utilisateur confirme.
Future<bool> confirmDeleteFolder(
    BuildContext context, UserFolder folder) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AppDialog(
      title: 'Supprimer le dossier\u00a0?',
      content: Text(
          'Veux-tu supprimer le dossier "${folder.label}" ? Cette action est irréversible.'),
      actions: [
        AppButton.quiet(
            label: 'Annuler', onPressed: () => Navigator.pop(context, false)),
        AppButton.danger(
            label: 'Supprimer', onPressed: () => Navigator.pop(context, true)),
      ],
    ),
  );
  return confirmed ?? false;
}
