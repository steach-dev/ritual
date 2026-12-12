import 'package:notes_api/notes_api.dart';
import 'package:test/test.dart';

void main() {
  final note = Note(
    id: 'n1',
    title: 'Groceries',
    tags: const ['home'],
    createdAt: DateTime.utc(2026, 1, 2, 3, 4),
    updatedAt: DateTime.utc(2026, 1, 5),
  );

  test('json uses UTC ISO times', () {
    expect(note.toJson()['createdAt'], '2026-01-02T03:04:00.000Z');
    expect(note.toJson()['archived'], false);
  });

  test('copyWith keeps createdAt', () {
    final changed = note.copyWith(
      title: 'Market',
      updatedAt: DateTime.utc(2026, 2),
    );
    expect(changed.createdAt, note.createdAt);
    expect(changed.title, 'Market');
  });

  test('byRecent puts the latest update first', () {
    final older = note.copyWith(updatedAt: DateTime.utc(2025));
    expect(([older, note]..sort(byRecent)).first, note);
  });
}
