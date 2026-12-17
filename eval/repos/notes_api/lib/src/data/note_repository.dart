import '../models/note.dart';
import '../models/note_draft.dart';

/// Where notes are kept.
abstract interface class NoteRepository {
  Future<List<Note>> all();

  Future<Note?> find(String id);

  /// Stores a new note created at [now] and returns it with its id.
  Future<Note> insert(NoteDraft draft, DateTime now);

  /// Replaces the fields of note [id] with [draft]; null when there is no such note.
  Future<Note?> replace(String id, NoteDraft draft, DateTime now);

  /// Stores [note] as it is, overwriting the note with its id.
  Future<Note> save(Note note);

  /// Whether a note was deleted.
  Future<bool> delete(String id);
}
