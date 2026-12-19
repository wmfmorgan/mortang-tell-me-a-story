#!/usr/bin/env bash
# Source of truth for the flutter CI job steps; .github/workflows/ci.yml calls this script.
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
[[ $ANALYZE_CEILING =~ ^[0-9]+$ ]] || {
  echo "ci_flutter: ceiling not an integer" >&2
  exit 1
}

if [ -n "${RUNNER_TEMP:-}" ]; then
  tmp_root="$RUNNER_TEMP"
else
  tmp_root="$(mktemp -d)"
  trap 'rm -rf "$tmp_root"' EXIT
fi
out="${tmp_root}/analyze.txt"
test_out="${tmp_root}/flutter_test.txt"

bash "${repo_root}/scripts/tools/check_overbuild.sh"
bash "${repo_root}/scripts/tools/check_hit_test_on_binding.sh"

cd "$app_dir"

flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed .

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

flutter test 2>&1 | tee "$test_out"

test_line=$(grep -E '^[0-9]{2}:[0-9]{2} \+[0-9]+' "$test_out" | tail -n 1 || true)
if [ -n "$test_line" ]; then
  p=$(printf '%s' "$test_line" | grep -Eo '\+[0-9]+' | head -n 1 | tr -d '+' || true)
  s=$(printf '%s' "$test_line" | grep -Eo '~[0-9]+' | head -n 1 | tr -d '~' || true)
else
  gh_line=$(
    grep -E '[0-9]+ tests? passed' "$test_out" | tail -n 1 || true
  )
  p=$(
    printf '%s' "$gh_line" | grep -Eo '[0-9]+ tests? passed' | head -n 1 | grep -Eo '^[0-9]+' || true
  )
  s=$(
    printf '%s' "$gh_line" | grep -Eo '[0-9]+ skipped' | head -n 1 | grep -Eo '^[0-9]+' || true
  )
fi
p=${p:-0}
s=${s:-0}

echo "ci_flutter: overbuild OK | format OK | analyze ${count}/${ANALYZE_CEILING} | tests +${p} ~${s} | exit 0"
