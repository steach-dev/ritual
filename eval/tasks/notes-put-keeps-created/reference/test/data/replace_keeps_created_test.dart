import 'package:notes_api/notes_api.dart';
import 'package:test/test.dart';

void main() {
  test('replace keeps createdAt', () async {
    final notes = InMemoryNoteRepository();
    final note = await notes.insert(
      const NoteDraft(title: 'a'),
      DateTime.utc(2026),
    );
    final replaced = await notes.replace(
      note.id,
      const NoteDraft(title: 'b'),
      DateTime.utc(2027),
    );
    expect(replaced!.createdAt, DateTime.utc(2026));
  });
}
