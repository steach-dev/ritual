/// A stored note. Times are UTC.
class Note {
  const Note({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.body = '',
    this.tags = const [],
    this.archived = false,
  });

  final String id;
  final String title;
  final String body;

  /// Lowercase, unique, in the order given.
  final List<String> tags;
  final bool archived;
  final DateTime createdAt;
  final DateTime updatedAt;

  Note copyWith({
    String? title,
    String? body,
    List<String>? tags,
    bool? archived,
    DateTime? updatedAt,
  }) => Note(
    id: id,
    title: title ?? this.title,
    body: body ?? this.body,
    tags: tags ?? this.tags,
    archived: archived ?? this.archived,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'tags': tags,
    'archived': archived,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };
}

/// Most recently updated first; ties by id.
int byRecent(Note a, Note b) {
  final byTime = b.updatedAt.compareTo(a.updatedAt);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}
