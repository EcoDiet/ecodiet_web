import 'package:eco_diet_v0/widgets/margin_wheel_scroll.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Page de 1280 px avec une liste centrée de 400 px de large : marges de
/// 440 px de chaque côté.
Future<ScrollController> _start(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = ScrollController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(MaterialApp(
    builder: (context, child) => MarginWheelScroll(child: child!),
    home: Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: ListView.builder(
            controller: controller,
            itemCount: 100,
            itemBuilder: (_, i) => SizedBox(height: 50, child: Text('$i')),
          ),
        ),
      ),
    ),
  ));
  return controller;
}

Future<void> _wheel(WidgetTester tester, Offset at, double dy) async {
  tester.binding.handlePointerEvent(PointerScrollEvent(
    position: at,
    scrollDelta: Offset(0, dy),
    kind: PointerDeviceKind.mouse,
  ));
  await tester.pump();
}

void main() {
  testWidgets('molette dans la marge : la liste du milieu défile',
      (tester) async {
    final controller = await _start(tester);
    await _wheel(tester, const Offset(100, 300), 200);
    expect(controller.offset, 200);
    await _wheel(tester, const Offset(1200, 300), -50);
    expect(controller.offset, 150);
  });

  testWidgets('molette sur la liste : un seul défilement, pas deux',
      (tester) async {
    final controller = await _start(tester);
    await _wheel(tester, const Offset(640, 300), 200);
    expect(controller.offset, 200);
  });
}
