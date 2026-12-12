import 'package:notes_api/notes_api.dart';
import 'package:test/test.dart';

void main() {
  late InMemoryNoteRepository notes;
  final now = DateTime.utc(2026, 3, 1);
  setUp(() => notes = InMemoryNoteRepository());

  test('insert assigns ids and times', () async {
    final first = await notes.insert(const NoteDraft(title: 'a'), now);
    final second = await notes.insert(const NoteDraft(title: 'b'), now);
    expect([first.id, second.id], ['n1', 'n2']);
    expect(first.updatedAt, now);
  });

  test('replace changes the fields and keeps archived', () async {
    final note = await notes.insert(const NoteDraft(title: 'a'), now);
    await notes.save(note.copyWith(archived: true));
    final replaced = await notes.replace(
      note.id,
      const NoteDraft(title: 'b'),
      now,
    );
    expect([replaced!.title, replaced.archived], ['b', true]);
  });

  test('replace and delete of a missing note', () async {
    expect(await notes.replace('n9', const NoteDraft(title: 'b'), now), isNull);
    expect(await notes.delete('n9'), isFalse);
  });
}
