import 'package:eco_diet_v0/utils/relative_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('relativeDate', () {
    final now = DateTime(2026, 12, 9, 12);
    expect(relativeDate(now.subtract(const Duration(seconds: 20)), now: now),
        "à l'instant");
    expect(relativeDate(now.subtract(const Duration(minutes: 5)), now: now),
        'il y a 5 min');
    expect(relativeDate(now.subtract(const Duration(hours: 3)), now: now),
        'il y a 3 h');
    expect(relativeDate(now.subtract(const Duration(days: 2)), now: now),
        'il y a 2 j');
    expect(relativeDate(DateTime(2026, 11, 3), now: now), '03/11/2026');
  });
}
