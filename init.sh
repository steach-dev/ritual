#!/usr/bin/env bash
# Baseline verification for the Ritual repo. Fails loudly on the first broken check.
set -euo pipefail
cd "$(dirname "$0")"

python3 -m json.tool feature_list.json >/dev/null || { echo "feature_list.json is not valid JSON"; exit 1; }
for f in AGENTS.md progress.md docs/PRD.md docs/ARCHITECTURE.md docs/PLAN.md; do
  [ -f "$f" ] || { echo "missing $f"; exit 1; }
done

if [ -f pubspec.yaml ]; then
  dart pub get
  dart format --output=none --set-exit-if-changed .
  dart analyze --fatal-infos
  # /dart-review metric limits (complexity, params, nesting, function length) from analysis_options.yaml.
  dart run dart_code_linter:metrics analyze lib --set-exit-on-violation-level=warning >/dev/null \
    || { dart run dart_code_linter:metrics analyze lib; exit 1; }
  if [ -d test ]; then dart test; fi
else
  echo "No pubspec.yaml yet: planning phase. feat-001 creates the Dart package."
fi

echo
echo "Baseline OK. Next: read feature_list.json, pick ONE feature, re-run ./init.sh before claiming done."
