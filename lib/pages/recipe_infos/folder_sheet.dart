import 'package:flutter/material.dart';

import '../../models/user.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_list_card.dart';
import '../../widgets/app_sheet.dart';

/// Le dossier choisi, ou `null` dans [folder] pour en créer un nouveau.
typedef FolderChoice = ({UserFolder? folder});

/// « Ajouter à un dossier » : les dossiers, puis de quoi en créer un. Retourne
/// `null` si la personne referme sans choisir.
Future<FolderChoice?> showFolderSheet(
    BuildContext context, List<UserFolder> folders) {
  return showAppSheet<FolderChoice>(
    context,
    title: 'Ajouter à un dossier',
    builder: (context) => Column(
      spacing: AppSpacing.l,
      children: [
        if (folders.isEmpty)
          Text('Aucun dossier créé', style: AppTextStyles.detail)
        else
          AppListCard(children: [
            for (final folder in folders)
              AppListRow(
                icon: Icons.folder_rounded,
                title: folder.label,
                onTap: () => Navigator.pop(context, (folder: folder)),
              ),
          ]),
        AppButton.secondary(
          label: 'Nouveau dossier',
          icon: Icons.add,
          onPressed: () => Navigator.pop(context, (folder: null)),
        ),
      ],
    ),
  );
}
