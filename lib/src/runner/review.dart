/// How much a review finding matters: blocking ones get one repair round, notes go to the bundle.
enum FindingSeverity { blocking, note }

/// One reviewer finding (ARCHITECTURE §4.3): about a criterion, or about the change in general.
class Finding {
  const Finding({
    required this.criterion,
    required this.severity,
    required this.file,
    required this.line,
    required this.text,
  });

  final String? criterion;
  final FindingSeverity severity;
  final String file;
  final int line;
  final String text;

  Map<String, Object?> toJson() => {
    'criterion': criterion,
    'severity': severity.name,
    'file': file,
    'line': line,
    'text': text,
  };

  @override
  String toString() =>
      '$file:$line ${criterion == null ? '' : '[$criterion] '}$text';
}

/// The JSON schema passed to the reviewer (`--json-schema`).
final findingsSchema = <String, Object?>{
  'type': 'object',
  'required': ['findings'],
  'additionalProperties': false,
  'properties': {
    'findings': {
      'type': 'array',
      'items': {
        'type': 'object',
        'required': ['criterion', 'severity', 'file', 'line', 'text'],
        'additionalProperties': false,
        'properties': {
          'criterion': {
            'type': ['string', 'null'],
          },
          'severity': {
            'enum': [
              for (final severity in FindingSeverity.values) severity.name,
            ],
          },
          'file': {'type': 'string'},
          'line': {'type': 'integer'},
          'text': {'type': 'string'},
        },
      },
    },
  },
};

/// The findings in [json], or every way it breaks [findingsSchema] (one message per path).
({List<Finding>? findings, List<String> errors}) parseFindings(Object? json) {
  final items = json is Map<String, Object?> ? json['findings'] : null;
  if (items is! List) {
    return (findings: null, errors: ['findings: missing or not a list']);
  }
  final errors = <String>[];
  final findings = [
    for (final (index, item) in items.indexed)
      ?_finding(item, 'findings[$index]', errors),
  ];
  return (findings: errors.isEmpty ? findings : null, errors: errors);
}

Finding? _finding(Object? item, String path, List<String> errors) {
  if (item is! Map<String, Object?>) {
    errors.add('$path: not an object');
    return null;
  }
  final severity = FindingSeverity.values.asNameMap()[item['severity']];
  final (criterion, file, line, text) = (
    item['criterion'],
    item['file'],
    item['line'],
    item['text'],
  );
  final problems = [
    if (severity == null)
      'severity must be one of ${FindingSeverity.values.map((value) => value.name).join(', ')}',
    if (criterion != null && criterion is! String)
      'criterion must be a string or null',
    if (file is! String) 'file must be a string',
    if (line is! int) 'line must be an integer',
    if (text is! String) 'text must be a string',
  ];
  errors.addAll([for (final problem in problems) '$path: $problem']);
  if (problems.isNotEmpty) return null;
  return Finding(
    criterion: criterion as String?,
    severity: severity!,
    file: file! as String,
    line: line! as int,
    text: text! as String,
  );
}

/// The reviewer's role: read-only, judge the green change against the contract.
const reviewerRole = '''
You are the reviewer in Ritual. The change below already passed every automated gate. Judge it
against the contract as a senior Dart and Flutter reviewer, read-only, and return findings as
structured output. Do not edit files.
- blocking: a criterion is not really met, the change breaks something, or it ignores the plan,
  the project's conventions or its design system. Name the criterion id when one applies.
- note: worth telling the human, not worth another round.
- Do not repeat what the gates already check (format, analyzer, test results). No findings is a
  valid answer.''';
