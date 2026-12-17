import 'dart:io';

import 'package:dart_frog/dart_frog.dart';
import 'package:notes_api/notes_api.dart';

Future<Response> onRequest(RequestContext context, String id) => guarded(
  () async => switch (context.request.method) {
    HttpMethod.get => await _read(context, id),
    HttpMethod.put => await _replace(context, id),
    HttpMethod.patch => await _patch(context, id),
    HttpMethod.delete => await _delete(context, id),
    _ => methodNotAllowed(),
  },
);

Future<Response> _read(RequestContext context, String id) async {
  final note = await context.read<NoteRepository>().find(id);
  return note == null
      ? notFound('Note $id')
      : Response.json(body: note.toJson());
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

/// `PATCH /notes/<id>`: fields absent from the body keep their value.
Future<Response> _patch(RequestContext context, String id) async {
  final notes = context.read<NoteRepository>();
  final note = await notes.find(id);
  if (note == null) return notFound('Note $id');
  final changes = await readJsonObject(context.request);
  final draft = NoteDraft.fromJson({
    'title': changes.containsKey('title') ? changes['title'] : note.title,
    'body': changes.containsKey('body') ? changes['body'] : note.body,
    'tags': changes.containsKey('tags') ? changes['tags'] : note.tags,
  });
  final saved = await notes.save(
    note.copyWith(
      title: draft.title,
      body: draft.body,
      tags: draft.tags,
      updatedAt: context.read<Clock>().now(),
    ),
  );
  return Response.json(body: saved.toJson());
}

Future<Response> _delete(RequestContext context, String id) async =>
    await context.read<NoteRepository>().delete(id)
    ? Response(statusCode: HttpStatus.noContent)
    : notFound('Note $id');
