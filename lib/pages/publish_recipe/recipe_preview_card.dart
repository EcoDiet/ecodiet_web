import 'dart:typed_data';
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/text_labels.dart' show countLabel;
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';

/// La carte telle qu'elle apparaîtra dans le catalogue ; la photo se
/// choisit en touchant son emplacement.
class RecipePreviewCard extends StatelessWidget {
  const RecipePreviewCard({
    super.key,
    required this.title,
    required this.pseudo,
    required this.durationMinutes,
    required this.portions,
    required this.photo,
    required this.photoMissing,
    required this.onPickPhoto,
  });

  final String title;

  /// Signature, durée et portions : `null` si elles ne sont pas connues.
  final String? pseudo;
  final int? durationMinutes;
  final int? portions;
  final Uint8List? photo;

  /// Photo oubliée lors d'un essai de publication : emplacement en rouge.
  final bool photoMissing;

  /// `null` pendant l'envoi.
  final VoidCallback? onPickPhoto;

  @override
  Widget build(BuildContext context) {
    final meta = [
      if (durationMinutes != null) '$durationMinutes min',
      if (portions != null) countLabel(portions!, 'portion'),
    ];
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 10,
            child: photo == null
                ? _EmptyPhoto(missing: photoMissing, onTap: onPickPhoto)
                : _ChosenPhoto(photo: photo!, onTap: onPickPhoto),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty ? 'Titre de ta recette' : title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: title.isEmpty
                      ? AppTextStyles.bodyStrong
                          .copyWith(color: AppColors.muted)
                      : AppTextStyles.bodyStrong,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text.rich(
                  TextSpan(children: [
                    if (pseudo != null)
                      TextSpan(
                        text: '@$pseudo',
                        style: AppTextStyles.label
                            .copyWith(color: AppColors.green),
                      ),
                    if (pseudo != null && meta.isNotEmpty)
                      const TextSpan(text: '  ·  '),
                    TextSpan(text: meta.join('  ·  ')),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.detail,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// La photo entière se touche ; le bouton dit à quoi ça sert, et c'est lui
/// seul que voient le clavier et les lecteurs d'écran.
class _ChosenPhoto extends StatelessWidget {
  const _ChosenPhoto({required this.photo, required this.onTap});

  final Uint8List photo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      canRequestFocus: false,
      excludeFromSemantics: true,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(photo, fit: BoxFit.cover),
          // Pendant l'envoi, la photo ne change plus.
          if (onTap != null)
            Positioned(
              right: AppSpacing.m,
              bottom: AppSpacing.m,
              child: AppButton.onDark(
                  label: 'Changer', icon: Icons.edit_rounded, onPressed: onTap),
            ),
        ],
      ),
    );
  }
}

class _EmptyPhoto extends StatelessWidget {
  const _EmptyPhoto({required this.missing, required this.onTap});

  final bool missing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = missing ? AppColors.error : AppColors.green;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.s),
      child: CustomPaint(
        foregroundPainter: _DashedBorder(
            color: missing ? AppColors.error : AppColors.fieldBorder),
        child: Material(
          color: AppColors.sand,
          borderRadius: AppRadius.field,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Center(
              // Rétrécit au lieu de déborder quand le texte est agrandi.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.s),
                  child: Column(
                    children: [
                      Icon(Icons.add_a_photo_outlined,
                          size: AppSizes.largeIcon, color: color),
                      const SizedBox(height: AppSpacing.s),
                      Text('Ajouter une photo',
                          style:
                              AppTextStyles.bodyStrong.copyWith(color: color)),
                      Text('Format paysage, plat bien éclairé',
                          style: AppTextStyles.detail),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bordure en pointillés de l'emplacement photo.
class _DashedBorder extends CustomPainter {
  const _DashedBorder({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..addRRect(AppRadius.field.toRRect(Offset.zero & size));
    for (final PathMetric metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
