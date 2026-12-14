import 'package:eco_diet_v0/rules/pseudo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pseudo : même règle que la base', () {
    for (final ok in [
      'chef_test',
      'Marie.L',
      'abc',
      'a' * 30,
      'cuisine_2026'
    ]) {
      expect(pseudoFormatError(ok), isNull, reason: ok);
      expect(pseudoPattern.hasMatch(ok), isTrue, reason: ok);
    }
    expect(pseudoFormatError(''), 'Choisis un pseudo.');
    expect(pseudoFormatError('ab'), '3 caractères au moins.');
    expect(pseudoFormatError('a' * 31), '30 caractères au plus.');
    for (final bad in ['Jean Dupont', 'chéf', 'chef-test', '@chef', 'chef!']) {
      expect(pseudoFormatError(bad), isNotNull, reason: bad);
    }
  });
}
