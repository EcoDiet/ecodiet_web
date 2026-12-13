import 'dart:typed_data';
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/text_labels.dart' show countLabel;
import 'publish_recipe_widgets.dart';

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
    return Container(
      decoration: publishCardDecoration,
      clipBehavior: Clip.antiAlias,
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
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.isEmpty ? 'Titre de ta recette' : title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    height: 1.25,
                    color: title.isEmpty ? Colors.grey[400] : AppColors.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text.rich(
                  TextSpan(children: [
                    if (pseudo != null)
                      TextSpan(
                        text: '@$pseudo',
                        style: const TextStyle(
                            color: AppColors.green,
                            fontWeight: FontWeight.w600),
                      ),
                    if (pseudo != null && meta.isNotEmpty)
                      const TextSpan(text: '  ·  '),
                    TextSpan(text: meta.join('  ·  ')),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: Colors.grey[700]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChosenPhoto extends StatelessWidget {
  const _ChosenPhoto({required this.photo, required this.onTap});

  final Uint8List photo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.memory(photo, fit: BoxFit.cover),
            Positioned(
              right: 10,
              bottom: 10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.edit_rounded, size: 14, color: AppColors.text),
                    SizedBox(width: 4),
                    Text('Changer',
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.text)),
                  ],
                ),
              ),
            ),
          ],
        ),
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
      padding: const EdgeInsets.all(8),
      child: CustomPaint(
        foregroundPainter: _DashedBorder(
            color: missing ? AppColors.error : const Color(0xFFB9AE98)),
        child: Material(
          color: const Color(0xFFFBF8F2),
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_a_photo_outlined, size: 30, color: color),
                const SizedBox(height: 6),
                Text(
                  'Ajouter une photo',
                  style: TextStyle(color: color, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  'Format paysage, plat bien éclairé',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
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
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, const Radius.circular(10)));
    for (final PathMetric metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
