import 'package:flutter/material.dart';

import '../../models/user.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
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
Future<FolderInput?> showFolderDialog(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initialLabel = '',
  Color initialColor = Colors.blue,
  String? hint,
}) {
  final controller = TextEditingController(text: initialLabel);
  // Comparées par valeur : la couleur relue d'un dossier est une `Color`,
  // celles proposées des `MaterialColor`.
  var selected = initialColor.toARGB32();

  return showDialog<FolderInput>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AppDialog(
        title: title,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              controller: controller,
              label: 'Nom du dossier',
              hint: hint,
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
                    selected: selected == color.toARGB32(),
                    onTap: () =>
                        setDialogState(() => selected = color.toARGB32()),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          AppButton.quiet(
              label: 'Annuler', onPressed: () => Navigator.pop(context)),
          AppButton.primary(
            label: confirmLabel,
            onPressed: () {
              final label = controller.text.trim();
              if (label.isEmpty) return;
              Navigator.pop(context, (label: label, color: Color(selected)));
            },
          ),
        ],
      ),
    ),
  );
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
