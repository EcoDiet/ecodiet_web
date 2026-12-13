import 'package:eco_diet_v0/pages/recipe_infos/score_card.dart';
import 'package:eco_diet_v0/utils/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester,
      {double width = 360, double textScale = 1, WidgetBuilder? details}) {
    return tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: SingleChildScrollView(
            child: Align(
              child: SizedBox(
                width: width,
                child: ScoreCard(
                  icon: Icons.eco,
                  title: 'Impact carbone',
                  subtitle: 'Très faible',
                  value: '1,1 kg CO2e',
                  unit: 'par kg de plat',
                  grade: (letter: 'A', color: AppColors.green),
                  details: details,
                ),
              ),
            ),
          ),
        ),
      ),
    ));
  }

  testWidgets('la valeur à côté du titre, dessous si la place manque',
      (tester) async {
    double left(String text) => tester.getRect(find.text(text)).left;
    await pump(tester);
    expect(left('1,1 kg CO2e'), greaterThan(left('Impact carbone')));
    await pump(tester, width: 280);
    expect(left('1,1 kg CO2e'), left('Impact carbone'));
    await pump(tester, textScale: 1.5);
    expect(left('1,1 kg CO2e'), left('Impact carbone'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('l en-tête déplie et replie le détail, et le dit',
      (tester) async {
    await pump(tester, details: (_) => const Text('détail'));
    expect(find.text('détail'), findsNothing);
    expect(tester.getSemantics(find.text('Impact carbone')),
        isSemantics(isButton: true, hasExpandedState: true, isExpanded: false));
    await tester.tap(find.text('Impact carbone'));
    await tester.pump();
    expect(find.text('détail'), findsOneWidget);
    await tester.tap(find.text('Impact carbone'));
    await tester.pump();
    expect(find.text('détail'), findsNothing);
  });

  testWidgets('sans détail : rien à déplier', (tester) async {
    await pump(tester);
    expect(find.byIcon(Icons.expand_more), findsNothing);
    expect(find.byType(InkWell), findsNothing);
  });
}
