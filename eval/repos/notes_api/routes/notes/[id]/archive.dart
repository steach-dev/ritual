import 'package:dart_frog/dart_frog.dart';
import 'package:notes_api/notes_api.dart';

/// `POST /notes/<id>/archive`: hides the note from the default list.
Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.post) return methodNotAllowed();
  final notes = context.read<NoteRepository>();
  final note = await notes.find(id);
  if (note == null) return notFound('Note $id');
  final archived = await notes.save(
    note.copyWith(archived: true, updatedAt: context.read<Clock>().now()),
  );
  return Response.json(body: archived.toJson());
}
