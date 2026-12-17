import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/core/date/weekday_label.dart';

void main() {
  test('Monday and Sunday', () {
    expect(weekdayInitial(DateTime(2026, 3, 9)), 'M');
    expect(weekdayInitial(DateTime(2026, 3, 15)), 'S');
  });
}
