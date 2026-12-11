import 'dart:io';

import 'package:dart_frog/dart_frog.dart';

Response onRequest(RequestContext context, String id) {
  final todoId = int.tryParse(id);
  if (todoId == null) return Response(statusCode: HttpStatus.notFound);
  return Response.json(
    body: {'id': todoId, 'title': 'Todo $todoId', 'done': false},
  );
}
