import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../cover_network_image.dart';

/// Photo d'une recette. Sans photo, ou si elle ne se charge pas : une feuille
/// sur fond vert, la même partout, à la taille près.
///
/// Doit recevoir des contraintes fixes, comme [CoverNetworkImage].
class RecipePhoto extends StatelessWidget {
  const RecipePhoto({
    super.key,
    required this.imageUrl,
    required this.leafSize,
  });

  /// Adresse prête à afficher ; `null` ou vide sans photo.
  final String? imageUrl;

  /// Taille de la feuille, selon la place de la photo.
  final double leafSize;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl ?? '';
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.green, AppColors.lightGreen],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Icon(Icons.eco,
              size: leafSize, color: Colors.white.withValues(alpha: 0.6)),
        ),
        if (url.isNotEmpty) CoverNetworkImage(imageUrl: url),
      ],
    );
  }
}
