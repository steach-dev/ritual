/// Whether a declarative custom rule blocks (`error`) or warns (`warn`).
enum RuleSeverity {
  error('error'),
  warn('warn');

  const RuleSeverity(this.id);

  final String id;

  static RuleSeverity? byId(String id) =>
      values.where((severity) => severity.id == id).firstOrNull;
}

/// A declarative team rule in `ritual.yaml` enforced via AST on changed files.
class CustomRule {
  const CustomRule({
    required this.id,
    required this.paths,
    required this.message,
    this.exclude = const [],
    this.forbidImport = const [],
    this.forbidCall = const [],
    this.severity = RuleSeverity.error,
  });

  final String id;

  /// Project-relative path globs this rule applies to (e.g. `lib/**`).
  final List<String> paths;

  /// Optional path globs exempt from this rule.
  final List<String> exclude;

  /// Forbidden import URI globs/literals (e.g. `package:http/**`, `dart:io`).
  final List<String> forbidImport;

  /// Forbidden function/method/constructor calls (e.g. `print`, `Navigator.push`).
  final List<String> forbidCall;

  /// Human/agent-facing explanation shown when the rule fires.
  final String message;

  final RuleSeverity severity;

  Map<String, Object?> toJson() => {
    'id': id,
    'paths': paths,
    if (exclude.isNotEmpty) 'exclude': exclude,
    if (forbidImport.isNotEmpty) 'forbid_import': forbidImport,
    if (forbidCall.isNotEmpty) 'forbid_call': forbidCall,
    'message': message,
    if (severity != RuleSeverity.error) 'severity': severity.id,
  };
}
