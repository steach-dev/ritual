import 'package:dart_frog/dart_frog.dart';
import 'package:notes_api/notes_api.dart';

/// `GET /tags`: tags of notes that are not archived, most used first, then by name.
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) return methodNotAllowed();
  final counts = <String, int>{};
  for (final note in await context.read<NoteRepository>().all()) {
    if (note.archived) continue;
    for (final tag in note.tags) {
      counts.update(tag, (count) => count + 1, ifAbsent: () => 1);
    }
  }
  final tags = counts.entries.toList()
    ..sort((a, b) {
      final byCount = b.value.compareTo(a.value);
      return byCount != 0 ? byCount : a.key.compareTo(b.key);
    });
  return Response.json(
    body: {
      'tags': [
        for (final tag in tags) {'name': tag.key, 'count': tag.value},
      ],
    },
  );
}
