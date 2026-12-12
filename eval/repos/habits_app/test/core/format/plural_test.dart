import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/core/format/plural.dart';

void main() {
  test('singular and plural', () {
    expect(plural(1, 'day'), '1 day');
    expect(plural(0, 'day'), '0 days');
    expect(plural(2, 'person', 'people'), '2 people');
  });
}
