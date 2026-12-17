import 'package:notes_api/notes_api.dart';
import 'package:test/test.dart';

void main() {
  test('accepts a full note and normalises tags', () {
    final draft = NoteDraft.fromJson({
      'title': '  Trip ',
      'body': 'Pack',
      'tags': ['Travel', 'travel', 'summer-2026'],
    });
    expect([draft.title, draft.body], ['Trip', 'Pack']);
    expect(draft.tags, ['travel', 'summer-2026']);
  });

  test('body and tags are optional', () {
    final draft = NoteDraft.fromJson({'title': 'Hi'});
    expect([draft.body, draft.tags], ['', isEmpty]);
  });

  test('names every bad field', () {
    expect(
      () => NoteDraft.fromJson({
        'title': ' ',
        'body': 3,
        'tags': ['no spaces'],
      }),
      throwsA(
        isA<ValidationException>().having(
          (error) => error.errors.keys,
          'fields',
          ['title', 'body', 'tags'],
        ),
      ),
    );
  });

  test('title length and tag count limits', () {
    expect(titleProblem('x' * 121), contains('120'));
    expect(tagsProblem(List.filled(11, 'a')), contains('10'));
    expect(tagsProblem(['ok-1']), isNull);
  });
}
