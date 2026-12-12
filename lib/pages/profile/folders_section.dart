import 'package:flutter/material.dart';

import '../../models/user.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/text_labels.dart' show countLabel;
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_empty_state.dart';
import '../../widgets/section_title.dart';

/// Ouvre la page du dossier ; le Future se termine au retour sur le profil.
Future<void> openFolder(BuildContext context, UserFolder folder) {
  return Navigator.pushNamed(context, '/folder', arguments: {
    'id': folder.folderId?.toString() ?? '',
    'label': folder.label,
    'color': folder.color,
  });
}

/// « Mes dossiers » : les dossiers en grille, ou de quoi créer le premier.
class FoldersSection extends StatelessWidget {
  const FoldersSection({
    super.key,
    required this.folders,
    required this.onCreate,
    required this.onEdit,
    required this.onOpen,
    this.onDelete,
    this.compact = false,
  });

  final List<UserFolder> folders;
  final VoidCallback onCreate;
  final ValueChanged<UserFolder> onEdit;
  final ValueChanged<UserFolder> onOpen;

  /// `null` : la suppression n'est pas proposée, « … » ouvre la modification.
  final ValueChanged<UserFolder>? onDelete;

  /// Téléphone : un « + » à la place de « Nouveau dossier ».
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          'Mes dossiers',
          action: compact
              ? AppIconButton.primary(
                  icon: Icons.add,
                  tooltip: 'Créer un dossier',
                  onPressed: onCreate)
              : AppButton.primary(
                  label: 'Nouveau dossier',
                  icon: Icons.add,
                  onPressed: onCreate),
        ),
        const SizedBox(height: AppSpacing.m),
        if (folders.isEmpty)
          AppEmptyState(
            icon: Icons.folder,
            title: 'Aucun dossier pour l\'instant.',
            message: compact
                ? 'Touche + pour en créer un et ranger tes recettes '
                    '(apéros, batch cooking…).'
                : 'Crée-en un avec « Nouveau dossier » pour ranger tes '
                    'recettes (apéros, batch cooking…).',
          )
        else
          LayoutBuilder(
            builder: (context, constraints) =>
                _grid(constraints.maxWidth >= _threeColumns ? 3 : 2),
          ),
      ],
    );
  }

  static const double _threeColumns = 440;

  /// Les cartes d'une même ligne ont la hauteur de la plus grande : un nom
  /// long ou un texte agrandi ne déborde jamais.
  Widget _grid(int columns) {
    return Column(
      children: [
        for (var start = 0; start < folders.length; start += columns) ...[
          if (start > 0) const SizedBox(height: AppSpacing.m),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = start; i < start + columns; i++) ...[
                  if (i > start) const SizedBox(width: AppSpacing.m),
                  Expanded(
                    child: i < folders.length
                        ? _tile(folders[i])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _tile(UserFolder folder) => FolderTile(
        key: ValueKey(folder.folderId),
        folder: folder,
        onOpen: () => onOpen(folder),
        onEdit: () => onEdit(folder),
        onDelete: onDelete == null ? null : () => onDelete!(folder),
      );
}

enum _FolderAction { edit, delete }

/// Carte d'un dossier : sa couleur, son nom et son nombre de recettes.
class FolderTile extends StatelessWidget {
  const FolderTile({
    super.key,
    required this.folder,
    required this.onOpen,
    required this.onEdit,
    this.onDelete,
  });

  final UserFolder folder;
  final VoidCallback onOpen;
  final VoidCallback onEdit;

  /// Voir [FoldersSection.onDelete].
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onOpen,
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.l, AppSpacing.xs, AppSpacing.xs, AppSpacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(Icons.folder_rounded, size: 28, color: folder.color),
              if (onDelete == null)
                AppIconButton(
                  icon: Icons.more_horiz,
                  tooltip: 'Modifier le dossier ${folder.label}',
                  onPressed: onEdit,
                )
              else
                _menu(onDelete!),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(folder.label,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyStrong),
                Text(countLabel(folder.recipeCount, 'recette'),
                    style: AppTextStyles.detail),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _menu(VoidCallback onDelete) {
    return PopupMenuButton<_FolderAction>(
      tooltip: 'Options du dossier ${folder.label}',
      icon: const Icon(Icons.more_horiz, color: AppColors.muted),
      iconSize: AppSizes.icon,
      color: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.field),
      // Lu au moment du choix : le dossier a pu être renommé, menu ouvert.
      onSelected: (action) => switch (action) {
        _FolderAction.edit => onEdit(),
        _FolderAction.delete => onDelete(),
      },
      itemBuilder: (_) => [
        _menuItem(_FolderAction.edit, Icons.edit_outlined, 'Modifier',
            AppColors.text),
        _menuItem(_FolderAction.delete, Icons.delete_outline, 'Supprimer',
            AppColors.error),
      ],
    );
  }

  static PopupMenuItem<_FolderAction> _menuItem(
      _FolderAction action, IconData icon, String label, Color color) {
    return PopupMenuItem(
      value: action,
      child: Row(
        children: [
          Icon(icon, size: AppSizes.smallIcon, color: color),
          const SizedBox(width: AppSpacing.m),
          Text(label, style: AppTextStyles.body.copyWith(color: color)),
        ],
      ),
    );
  }
}
