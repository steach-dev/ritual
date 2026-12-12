import 'dart:io';

import 'package:dart_frog/dart_frog.dart';

/// A JSON problem response: `{"title", "status", "errors"?}`.
Response problem(
  int status,
  String title, {
  Map<String, String> errors = const {},
}) => Response.json(
  statusCode: status,
  body: {
    'title': title,
    'status': status,
    if (errors.isNotEmpty) 'errors': errors,
  },
);

/// 404 for a missing [what].
Response notFound(String what) =>
    problem(HttpStatus.notFound, '$what not found');

/// 405, for methods a route does not handle.
Response methodNotAllowed() =>
    problem(HttpStatus.methodNotAllowed, 'Method not allowed');
