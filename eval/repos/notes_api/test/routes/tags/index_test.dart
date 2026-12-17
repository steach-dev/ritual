import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../../support/api_harness.dart';

import '../../../routes/tags/index.dart' as route;

void main() {
  test('counts tags of live notes, most used first', () async {
    final api = ApiHarness();
    await api.seed('a', tags: ['work', 'urgent']);
    await api.seed('b', tags: ['work']);
    await api.seed('c', tags: ['home']);
    final archived = await api.seed('d', tags: ['home', 'home-2']);
    await api.notes.save(archived.copyWith(archived: true));
    final json = await jsonOf(
      await route.onRequest(api.context(HttpMethod.get, '/tags')),
    );
    expect(json['tags'], [
      {'name': 'work', 'count': 2},
      {'name': 'home', 'count': 1},
      {'name': 'urgent', 'count': 1},
    ]);
  });
}
