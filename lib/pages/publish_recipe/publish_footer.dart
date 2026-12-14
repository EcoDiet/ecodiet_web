import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/text_labels.dart' show joinFrench;
import '../../widgets/app_button.dart';
import 'publish_recipe_widgets.dart';

/// Barre fixe du bas : ce qui manque encore, puis « Publier ».
class PublishFooter extends StatelessWidget {
  const PublishFooter({
    super.key,
    required this.horizontalPadding,
    required this.missing,
    required this.tried,
    required this.isSending,
    required this.error,
    required this.onPublish,
  });

  final double horizontalPadding;

  /// Ce qui manque encore ; vide si la recette est prête.
  final List<String> missing;

  /// Après un essai incomplet : la liste entière, en rouge.
  final bool tried;
  final bool isSending;

  /// Erreur d'envoi ou de photo, affichée au-dessus.
  final String? error;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    final ready = missing.isEmpty;
    final String status;
    if (ready) {
      status = 'Prête à être publiée';
    } else if (tried || missing.length <= 3) {
      status = 'Il manque ${joinFrench(missing)}.';
    } else {
      status = 'Il manque ${missing.take(2).join(', ')} '
          'et ${missing.length - 2} autres éléments.';
    }
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.cardDivider)),
      ),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.m),
      child: PublishContentWidth(
        horizontalPadding: horizontalPadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (error case final error?) _ErrorBox(message: error),
            Row(
              children: [
                if (isSending || ready) ...[
                  SizedBox.square(
                    dimension: AppSizes.smallIcon,
                    child: isSending
                        ? const CircularProgressIndicator(strokeWidth: 2)
                        : const Icon(Icons.check_circle_rounded,
                            color: AppColors.green, size: AppSizes.smallIcon),
                  ),
                  const SizedBox(width: AppSpacing.s),
                ],
                Expanded(
                  child: Text(
                    status,
                    maxLines: tried ? 4 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: ready
                        ? AppTextStyles.label.copyWith(color: AppColors.green)
                        : tried
                            ? AppTextStyles.label
                                .copyWith(color: AppColors.error)
                            : AppTextStyles.detail,
                  ),
                ),
                const SizedBox(width: AppSpacing.m),
                AppButton.primary(
                    label: isSending ? 'Publication…' : 'Publier',
                    icon: isSending ? null : Icons.publish_rounded,
                    onPressed: isSending ? null : onPublish),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.m),
        padding: const EdgeInsets.all(AppSpacing.m),
        decoration: const BoxDecoration(
            color: AppColors.redTint, borderRadius: AppRadius.field),
        child: Row(children: [
          const Icon(Icons.error_outline_rounded,
              color: AppColors.error, size: AppSizes.icon),
          const SizedBox(width: AppSpacing.s),
          Expanded(child: Text(message, style: AppTextStyles.body)),
        ]),
      ),
    );
  }
}
