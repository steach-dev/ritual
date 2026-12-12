import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:notes_api/notes_api.dart';

Future<Response> onRequest(RequestContext context, String id) => guarded(
  () async => switch (context.request.method) {
    HttpMethod.get => await _read(context, id),
    HttpMethod.put => await _replace(context, id),
    HttpMethod.delete => await _delete(context, id),
    _ => methodNotAllowed(),
  },
);

/// `GET /notes/<id>`, answering 304 when If-None-Match carries the note's current ETag.
Future<Response> _read(RequestContext context, String id) async {
  final note = await context.read<NoteRepository>().find(id);
  if (note == null) return notFound('Note $id');
  final etag = '"${note.id}-${note.updatedAt.microsecondsSinceEpoch}"';
  final headers = {HttpHeaders.etagHeader: etag};
  if (context.request.headers[HttpHeaders.ifNoneMatchHeader] == etag) {
    return Response(statusCode: HttpStatus.notModified, headers: headers);
  }
  return Response.json(body: note.toJson(), headers: headers);
}

/// `PUT /notes/<id>`: every field of the note is replaced by the body.
Future<Response> _replace(RequestContext context, String id) async {
  final draft = NoteDraft.fromJson(await readJsonObject(context.request));
  final note = await context.read<NoteRepository>().replace(
    id,
    draft,
    context.read<Clock>().now(),
  );
  return note == null
      ? notFound('Note $id')
      : Response.json(body: note.toJson());
}

Future<Response> _delete(RequestContext context, String id) async =>
    await context.read<NoteRepository>().delete(id)
    ? Response(statusCode: HttpStatus.noContent)
    : notFound('Note $id');
