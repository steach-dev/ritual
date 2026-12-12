import 'package:notes_api/notes_api.dart';
import 'package:test/test.dart';

void main() {
  test('past the end', () {
    expect(
      const PageRequest(offset: 9).pageOf([1], (item) => item)['items'],
      isEmpty,
    );
  });
}
