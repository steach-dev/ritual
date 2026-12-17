import 'package:dart_frog/dart_frog.dart';
import 'package:notes_api/notes_api.dart';

final _notes = InMemoryNoteRepository();

Handler middleware(Handler handler) => handler
    .use(requestLogger())
    .use(provider<NoteRepository>((_) => _notes))
    .use(provider<Clock>((_) => Clock(() => DateTime.now().toUtc())));
