import 'dart:io';

import 'package:dart_frog/dart_frog.dart';

import '../models/validation_exception.dart';
import 'problem.dart';

/// Runs [handler]; a [ValidationException] becomes a 400 problem listing the bad fields.
Future<Response> guarded(Future<Response> Function() handler) async {
  try {
    return await handler();
  } on ValidationException catch (error) {
    return problem(HttpStatus.badRequest, error.message, errors: error.errors);
  }
}
