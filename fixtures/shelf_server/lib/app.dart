import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

const _json = {'content-type': 'application/json'};

/// Builds the request handler; kept separate from `bin/server.dart` so tests call it directly.
Handler buildHandler() {
  final router = Router()
    ..get('/health', (Request _) => Response.ok('ok'))
    ..get('/todos/<id|[0-9]+>', (Request _, String id) {
      return Response.ok(
        jsonEncode({'id': int.parse(id), 'title': 'Todo $id', 'done': false}),
        headers: _json,
      );
    });
  return const Pipeline().addMiddleware(logRequests()).addHandler(router.call);
}
