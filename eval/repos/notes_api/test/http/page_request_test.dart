import 'package:notes_api/notes_api.dart';
import 'package:test/test.dart';

void main() {
  test('defaults', () {
    final page = PageRequest.fromQuery({});
    expect([page.limit, page.offset], [20, 0]);
  });

  test('rejects out of range and non-numeric values', () {
    for (final query in [
      {'limit': '0'},
      {'limit': '101'},
      {'offset': '-1'},
      {'limit': 'ten'},
    ]) {
      expect(
        () => PageRequest.fromQuery(query),
        throwsA(isA<ValidationException>()),
        reason: '$query',
      );
    }
  });

  test('pageOf slices and counts', () {
    const page = PageRequest(limit: 2, offset: 1);
    expect(page.pageOf([1, 2, 3, 4], (item) => item), {
      'items': [2, 3],
      'total': 4,
      'limit': 2,
      'offset': 1,
    });
  });

  test('last partial page', () {
    const page = PageRequest(limit: 3, offset: 3);
    expect(page.pageOf([1, 2, 3, 4], (item) => item)['items'], [4]);
  });
}
