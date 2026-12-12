/// Input that cannot be accepted; [errors] maps a field name to what is wrong with it.
class ValidationException implements Exception {
  const ValidationException(this.message, [this.errors = const {}]);

  final String message;
  final Map<String, String> errors;

  @override
  String toString() => 'ValidationException: $message $errors';
}
