import 'package:flutter/material.dart';

import '../utils/app_style.dart';

/// Cartes côte à côte qui défilent, construites au fil du défilement : une
/// longue liste reste légère.
class CardCarousel extends StatelessWidget {
  const CardCarousel({
    super.key,
    required this.height,
    required this.cardWidth,
    required this.itemCount,
    required this.itemBuilder,
    this.sideMargin = 0,
  });

  final double height;
  final double cardWidth;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// Marge de chaque côté, que les cartes traversent en défilant : sur
  /// téléphone, elles vont ainsi jusqu'au bord de l'écran.
  final double sideMargin;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ClipRect(
        clipper: const _SideClipper(),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: EdgeInsets.symmetric(horizontal: sideMargin),
          itemCount: itemCount,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.m),
          itemBuilder: (context, i) =>
              SizedBox(width: cardWidth, child: itemBuilder(context, i)),
        ),
      ),
    );
  }
}

/// Coupe les cartes à gauche et à droite, là où la liste ne répond plus, mais
/// laisse leur ombre dépasser en haut et en bas.
class _SideClipper extends CustomClipper<Rect> {
  const _SideClipper();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, -AppSpacing.m, size.width, size.height + AppSpacing.m);

  @override
  bool shouldReclip(_SideClipper oldClipper) => false;
}
