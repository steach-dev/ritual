import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:test/test.dart';

import '../../support/api_harness.dart';

import '../../../routes/notes/index.dart' as route;

void main() {
  late ApiHarness api;
  setUp(() => api = ApiHarness());

  group('GET', () {
    test('lists the latest first with paging info', () async {
      await api.seed('old');
      api.now = api.now.add(const Duration(hours: 1));
      await api.seed('new');
      final json = await jsonOf(
        await route.onRequest(api.context(HttpMethod.get, '/notes')),
      );
      expect(
        [for (final item in json['items']! as List) (item as Map)['title']],
        ['new', 'old'],
      );
      expect(json['total'], 2);
    });

    test('filters by tag and leaves archived notes out', () async {
      await api.seed('a', tags: ['work']);
      final archived = await api.seed('b', tags: ['work']);
      await api.notes.save(archived.copyWith(archived: true));
      await api.seed('c');
      final json = await jsonOf(
        await route.onRequest(api.context(HttpMethod.get, '/notes?tag=WORK')),
      );
      expect(json['total'], 1);
    });

    test('archived=true lists only archived notes', () async {
      final note = await api.seed('a');
      await api.notes.save(note.copyWith(archived: true));
      await api.seed('b');
      final json = await jsonOf(
        await route.onRequest(
          api.context(HttpMethod.get, '/notes?archived=true'),
        ),
      );
      expect(json['total'], 1);
    });

    test('limit and offset', () async {
      for (final title in ['a', 'b', 'c']) {
        await api.seed(title);
      }
      final json = await jsonOf(
        await route.onRequest(
          api.context(HttpMethod.get, '/notes?limit=2&offset=1'),
        ),
      );
      expect((json['items']! as List).length, 2);
    });

    test('bad paging is a 400 problem', () async {
      final response = await route.onRequest(
        api.context(HttpMethod.get, '/notes?limit=500'),
      );
      expect(response.statusCode, HttpStatus.badRequest);
      expect((await jsonOf(response))['errors'], {'limit': 'must be 1 to 100'});
    });
  });

  group('POST', () {
    test('creates a note', () async {
      final response = await route.onRequest(
        api.context(
          HttpMethod.post,
          '/notes',
          body: {
            'title': 'Hello',
            'tags': ['a'],
          },
        ),
      );
      expect(response.statusCode, HttpStatus.created);
      expect(response.headers[HttpHeaders.locationHeader], '/notes/n1');
      expect((await api.notes.find('n1'))!.title, 'Hello');
    });

    test('invalid notes are 400 problems', () async {
      final response = await route.onRequest(
        api.context(HttpMethod.post, '/notes', body: {'title': ''}),
      );
      expect(response.statusCode, HttpStatus.badRequest);
      expect((await jsonOf(response))['errors'], {'title': 'is required'});
    });

    test('a body that is not an object is a 400', () async {
      final response = await route.onRequest(
        api.context(HttpMethod.post, '/notes', body: '[1]'),
      );
      expect(response.statusCode, HttpStatus.badRequest);
    });
  });

  test('other methods are 405', () async {
    final response = await route.onRequest(
      api.context(HttpMethod.delete, '/notes'),
    );
    expect(response.statusCode, HttpStatus.methodNotAllowed);
  });
}
