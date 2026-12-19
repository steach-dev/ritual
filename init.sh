#!/usr/bin/env bash
# Baseline verification for the Ritual repo. Fails loudly on the first broken check.
set -euo pipefail
cd "$(dirname "$0")"

dart pub get
# Unresolved fixtures are formatted with the newest style, and their tests resolve offline.
for spec in fixtures/*/pubspec.yaml; do
  fixture=${spec%/pubspec.yaml}
  [ -f "$fixture/.dart_tool/package_config.json" ] || (cd "$fixture" && flutter pub get)
done
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
# Metric limits (complexity, params, nesting, function length) from analysis_options.yaml.
dart run dart_code_linter:metrics analyze lib --set-exit-on-violation-level=warning >/dev/null \
  || { dart run dart_code_linter:metrics analyze lib; exit 1; }
dart test

echo
echo "Baseline OK."
