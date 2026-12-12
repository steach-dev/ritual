import 'validation_exception.dart';

/// Longest title accepted.
const maxTitleLength = 120;

/// Most tags a note may have.
const maxTags = 10;

final _tagPattern = RegExp(r'^[a-z0-9-]+$');

/// The fields a client sends to create or replace a note, already validated.
class NoteDraft {
  const NoteDraft({required this.title, this.body = '', this.tags = const []});

  /// Validates a request body. Throws [ValidationException] naming every bad field.
  factory NoteDraft.fromJson(Map<String, Object?> json) {
    final title = json['title'];
    final body = json['body'] ?? '';
    final tags = json['tags'] ?? const <Object?>[];
    final errors = {
      'title': ?titleProblem(title),
      if (body is! String) 'body': 'must be a string',
      'tags': ?tagsProblem(tags),
    };
    if (errors.isNotEmpty) throw ValidationException('Invalid note', errors);
    return NoteDraft(
      title: (title as String).trim(),
      body: body as String,
      tags: normalizedTags(tags as List<Object?>),
    );
  }

  final String title;
  final String body;
  final List<String> tags;
}

/// What is wrong with [title], or null when it is acceptable.
String? titleProblem(Object? title) => switch (title) {
  String() when title.trim().isEmpty => 'is required',
  String() when title.trim().length > maxTitleLength =>
    'must be at most $maxTitleLength characters',
  String() => null,
  _ => 'is required',
};

/// What is wrong with [tags], or null when they are acceptable.
String? tagsProblem(Object? tags) {
  if (tags is! List) return 'must be a list of strings';
  if (tags.length > maxTags) return 'must have at most $maxTags tags';
  for (final tag in tags) {
    if (tag is! String || !_tagPattern.hasMatch(tag.toLowerCase())) {
      return 'may only use letters, digits and dashes';
    }
  }
  return null;
}

/// [tags] lowercased with duplicates removed, first occurrence kept.
List<String> normalizedTags(List<Object?> tags) =>
    {for (final tag in tags) (tag as String).toLowerCase()}.toList();
