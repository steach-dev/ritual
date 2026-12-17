import 'package:flutter_test/flutter_test.dart';
import 'package:recipes_app/core/format/quantity.dart';

void main() {
  test('quantities drop trailing zeros', () {
    expect(formatQuantity(2), '2');
    expect(formatQuantity(1.5), '1.5');
    expect(formatQuantity(0.25), '0.25');
  });

  test('minutes', () {
    expect(formatMinutes(45), '45 min');
    expect(formatMinutes(75), '1 h 15 min');
    expect(formatMinutes(120), '2 h');
  });
}
