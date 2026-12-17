import 'package:dart_frog/dart_frog.dart';

import '../models/validation_exception.dart';

/// The request body as a JSON object. Throws [ValidationException] for anything else.
Future<Map<String, Object?>> readJsonObject(Request request) async {
  try {
    final body = await request.json();
    if (body is Map<String, Object?>) return body;
  } on FormatException {
    // Falls through to the validation error below.
  }
  throw const ValidationException('Invalid body', {
    'body': 'must be a JSON object',
  });
}
