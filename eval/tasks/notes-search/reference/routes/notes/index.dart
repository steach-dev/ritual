import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:notes_api/notes_api.dart';

Future<Response> onRequest(RequestContext context) => guarded(
  () async => switch (context.request.method) {
    HttpMethod.get => await _list(context),
    HttpMethod.post => await _create(context),
    _ => methodNotAllowed(),
  },
);

/// `GET /notes?q=&tag=&archived=&limit=&offset=`, most recently updated first.
Future<Response> _list(RequestContext context) async {
  final query = context.request.uri.queryParameters;
  final page = PageRequest.fromQuery(query);
  final tag = query['tag']?.toLowerCase();
  final archived = query['archived'] == 'true';
  final text = (query['q'] ?? '').toLowerCase();
  final notes = [
    for (final note in await context.read<NoteRepository>().all())
      if (note.archived == archived &&
          (tag == null || note.tags.contains(tag)) &&
          _mentions(note, text))
        note,
  ]..sort(byRecent);
  return Response.json(body: page.pageOf(notes, (note) => note.toJson()));
}

/// `POST /notes` with a [NoteDraft] body.
Future<Response> _create(RequestContext context) async {
  final draft = NoteDraft.fromJson(await readJsonObject(context.request));
  final note = await context.read<NoteRepository>().insert(
    draft,
    context.read<Clock>().now(),
  );
  return Response.json(
    statusCode: HttpStatus.created,
    headers: {HttpHeaders.locationHeader: '/notes/${note.id}'},
    body: note.toJson(),
  );
}

bool _mentions(Note note, String text) =>
    note.title.toLowerCase().contains(text) ||
    note.body.toLowerCase().contains(text);
