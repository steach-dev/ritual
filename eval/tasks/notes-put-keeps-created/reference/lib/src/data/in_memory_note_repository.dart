import '../models/note.dart';
import '../models/note_draft.dart';
import 'note_repository.dart';

/// Notes in memory; ids are `n1`, `n2`, ...
class InMemoryNoteRepository implements NoteRepository {
  final _notes = <String, Note>{};
  var _nextId = 1;

  @override
  Future<List<Note>> all() async => _notes.values.toList();

  @override
  Future<Note?> find(String id) async => _notes[id];

  @override
  Future<Note> insert(NoteDraft draft, DateTime now) async {
    final note = Note(
      id: 'n${_nextId++}',
      title: draft.title,
      body: draft.body,
      tags: draft.tags,
      createdAt: now,
      updatedAt: now,
    );
    return _notes[note.id] = note;
  }

  @override
  Future<Note?> replace(String id, NoteDraft draft, DateTime now) async {
    final existing = _notes[id];
    if (existing == null) return null;
    return _notes[id] = Note(
      id: id,
      title: draft.title,
      body: draft.body,
      tags: draft.tags,
      archived: existing.archived,
      createdAt: existing.createdAt,
      updatedAt: now,
    );
  }

  @override
  Future<Note> save(Note note) async => _notes[note.id] = note;

  @override
  Future<bool> delete(String id) async => _notes.remove(id) != null;
}
