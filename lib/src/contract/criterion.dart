/// How an acceptance criterion is proven (ARCHITECTURE §3.5), with its contract YAML id.
enum CriterionCheck {
  widgetTest('widget_test'),
  unitTest('unit_test'),
  probe('probe'),
  httpProbe('http_probe'),
  review('review');

  const CriterionCheck(this.id);

  final String id;

  /// Proven by a test whose name starts with the criterion id (G7).
  bool get byTest => this == widgetTest || this == unitTest;
}

/// What a task may change: path globs, and whether it may add dependencies.
typedef TaskScope = ({List<String> allow, bool denyNewDependencies});

/// One acceptance criterion of a task contract (feat-013 reads these from contract.yaml).
class Criterion {
  const Criterion({required this.id, required this.text, required this.verify});

  final String id;
  final String text;
  final CriterionCheck verify;
}
