import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/text_labels.dart' show joinFrench;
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
        border: Border(top: BorderSide(color: publishLineColor)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: PublishContentWidth(
        horizontalPadding: horizontalPadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (error != null) _ErrorBox(message: error!),
            Row(
              children: [
                if (ready)
                  const Padding(
                    padding: EdgeInsets.only(right: 6),
                    child: Icon(Icons.check_circle_rounded,
                        color: AppColors.green, size: 18),
                  ),
                Expanded(
                  child: Text(
                    status,
                    maxLines: tried ? 4 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          ready || tried ? FontWeight.w600 : FontWeight.w400,
                      color: ready
                          ? AppColors.green
                          : tried
                              ? AppColors.error
                              : Colors.grey[700],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _publishButton(),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _publishButton() {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.green,
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      onPressed: isSending ? null : onPublish,
      icon: isSending
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white),
            )
          : const Icon(Icons.publish_rounded, size: 18),
      label: Text(isSending ? 'Publication…' : 'Publier'),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFDECEA),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(children: [
        const Icon(Icons.error_outline, color: AppColors.error, size: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(message, style: const TextStyle(fontSize: 13))),
      ]),
    );
  }
}
