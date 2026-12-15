#!/usr/bin/env bash
# Runs the flutter CI job steps (see .github/workflows/ci.yml). Single source for analyze ceiling: scripts/tools/analyze_ceiling.
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
app_dir="${repo_root}/apps/tell_me_a_story"
ceiling_file="${repo_root}/scripts/tools/analyze_ceiling"

if [ ! -f "$ceiling_file" ]; then
  echo "ci_flutter: missing ${ceiling_file}" >&2
  exit 1
fi
ANALYZE_CEILING="$(tr -d '[:space:]' <"$ceiling_file")"
if [ -z "$ANALYZE_CEILING" ]; then
  echo "ci_flutter: empty analyze ceiling in ${ceiling_file}" >&2
  exit 1
fi

bash "${repo_root}/scripts/tools/check_overbuild.sh"

cd "$app_dir"

flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed .

out="${RUNNER_TEMP:-/tmp}/analyze.txt"
set +e
flutter analyze --no-fatal-infos --no-fatal-warnings 2>&1 | tee "$out"
rc=${PIPESTATUS[0]}
set -e
if grep -qF 'error •' "$out"; then
  echo "flutter analyze: errors found (exit $rc)" >&2
  exit 1
fi
if grep -qF 'No issues found!' "$out"; then
  count=0
else
  count=$( { grep -vF '•' "$out" | grep -Eo '[0-9]+ issues? found\.' | tail -n 1 | grep -Eo '^[0-9]+'; } || true )
fi
if [ -z "$count" ]; then
  echo "flutter analyze: no issue count in the output (exit $rc)" >&2
  exit 1
fi
echo "flutter analyze: $count issues (ceiling $ANALYZE_CEILING, exit $rc)"
if [ "$count" -gt "$ANALYZE_CEILING" ]; then
  echo "flutter analyze: $count issues is over the ceiling of $ANALYZE_CEILING" >&2
  exit 1
fi
if [ "$rc" -ne 0 ]; then
  echo "flutter analyze: exit $rc with no error lines" >&2
  exit 1
fi

flutter test