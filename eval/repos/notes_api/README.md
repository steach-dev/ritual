# notes_api

A Dart Frog server for notes. Run it with `dart_frog dev`.

| Route | Methods | |
|---|---|---|
| `/` | GET | health |
| `/notes` | GET, POST | list (`?tag=`, `?archived=true`, `?limit=`, `?offset=`), create |
| `/notes/<id>` | GET, PUT, DELETE | read, replace, delete |
| `/notes/<id>/archive` | POST | archive |
| `/tags` | GET | tags with note counts |

Errors are JSON problems: `{"title": ..., "status": ..., "errors": {field: message}}`.
Domain code lives in `lib/src` (`models`, `data`, `http`); routes stay thin.
