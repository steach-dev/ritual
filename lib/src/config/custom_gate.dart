/// A user-configured deterministic command run by G13 (`gates.custom` in `ritual.yaml`).
class CustomGateConfig {
  const CustomGateConfig({
    required this.name,
    required this.run,
    this.blocking = true,
    this.timeoutSeconds = defaultTimeoutSeconds,
  });

  static const defaultTimeoutSeconds = 120;

  final String name;
  final String run;
  final bool blocking;
  final int timeoutSeconds;

  Map<String, Object?> toJson() => {
    'name': name,
    'run': run,
    if (!blocking) 'blocking': false,
    if (timeoutSeconds != defaultTimeoutSeconds)
      'timeout_seconds': timeoutSeconds,
  };
}
