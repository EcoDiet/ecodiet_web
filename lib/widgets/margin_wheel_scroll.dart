import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Molette (ou pavé tactile) dans les marges d'une page : fait défiler la
/// page comme si le curseur était au milieu.
///
/// Sur grand écran, beaucoup de pages centrent leur contenu dans une colonne
/// de largeur limitée ; seule cette colonne réagissait à la molette. Ici,
/// un défilement que personne n'a pris (le curseur n'est sur aucune zone qui
/// défile) est renvoyé au même endroit en hauteur, mais au centre de la page.
/// Une zone qui défile sous le curseur reste prioritaire : Flutter ne retient
/// que la première qui se manifeste, en partant de la plus profonde.
class MarginWheelScroll extends StatefulWidget {
  const MarginWheelScroll({super.key, required this.child});

  final Widget child;

  @override
  State<MarginWheelScroll> createState() => _MarginWheelScrollState();
}

class _MarginWheelScrollState extends State<MarginWheelScroll> {
  /// Vrai pendant l'envoi du défilement déplacé au centre : s'il ne trouve
  /// rien à faire défiler non plus, on s'arrête là.
  bool _forwarding = false;

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || _forwarding) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (resolved) {
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final centerX = box.localToGlobal(box.size.center(Offset.zero)).dx;
      if ((resolved.position.dx - centerX).abs() < 1) return;
      final source = (resolved.original ?? resolved) as PointerScrollEvent;
      final moved =
          source.copyWith(position: Offset(centerX, resolved.position.dy));
      // Après la fin du traitement de l'événement d'origine.
      scheduleMicrotask(() {
        if (!mounted) return;
        _forwarding = true;
        try {
          GestureBinding.instance.handlePointerEvent(moved);
        } finally {
          _forwarding = false;
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerSignal: _onPointerSignal,
      child: widget.child,
    );
  }
}
