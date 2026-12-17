import 'dart:convert';

import 'package:dart_frog/dart_frog.dart';
import 'package:mocktail/mocktail.dart';
import 'package:notes_api/notes_api.dart';

class _MockRequestContext extends Mock implements RequestContext {}

/// An in-memory repository and a settable clock, and request contexts that provide both.
class ApiHarness {
  final notes = InMemoryNoteRepository();

  /// What the clock reads; tests move it forward.
  DateTime now = DateTime.utc(2026, 3, 1, 12);

  /// A context for [method] on [path] (with query), with an optional JSON [body] and [headers].
  RequestContext context(
    HttpMethod method,
    String path, {
    Object? body,
    Map<String, Object> headers = const {},
  }) {
    final context = _MockRequestContext();
    final request = Request(
      method.value,
      Uri.parse('http://localhost$path'),
      headers: headers,
      body: body == null ? null : (body is String ? body : jsonEncode(body)),
    );
    when(() => context.request).thenReturn(request);
    when(() => context.read<NoteRepository>()).thenReturn(notes);
    when(() => context.read<Clock>()).thenReturn(Clock(() => now));
    return context;
  }

  /// Stores a note created at [now].
  Future<Note> seed(
    String title, {
    String body = '',
    List<String> tags = const [],
  }) => notes.insert(NoteDraft(title: title, body: body, tags: tags), now);
}

/// The JSON object of [response].
Future<Map<String, Object?>> jsonOf(Response response) async =>
    (await response.json()) as Map<String, Object?>;
