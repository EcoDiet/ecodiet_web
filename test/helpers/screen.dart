import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Donne à l'écran la taille [size], jusqu'à la fin du test. Pour la changer en
/// cours de route, `tester.view.physicalSize` suffit.
void setScreenSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Touche [finder], amené à l'écran s'il le faut, et attend la fin des
/// animations.
Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}
