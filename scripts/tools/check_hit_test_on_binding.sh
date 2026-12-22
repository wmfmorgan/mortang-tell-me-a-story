#!/usr/bin/env bash
# Fail when a test expects hitTestOnBinding(...) to be non-null; that is always true.
# Catches only the inline or multi-line expect(hitTestOnBinding(...), isNotNull) form,
# not a value stored in a variable first.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

test_dir="apps/tell_me_a_story/test"
pattern='hitTestOnBinding\([^)]*\)[^;]*isNotNull|isNotNull[^;]*hitTestOnBinding\('
tmp="${TMPDIR:-/tmp}/check_hit_test_on_binding.$$"

set +e
grep -rzEl "$pattern" "$test_dir" --include='*.dart' >"$tmp"
ec=$?
set -e

if [ "$ec" -eq 1 ]; then
  rm -f "$tmp"
  echo "check_hit_test_on_binding: no hitTestOnBinding(... isNotNull) assertions in tests"
  exit 0
fi
if [ "$ec" -eq 0 ]; then
  echo "check_hit_test_on_binding: replace isNotNull with a real hit target:" >&2
  tr '\0' '\n' <"$tmp" >&2
  rm -f "$tmp"
  exit 1
fi
rm -f "$tmp"
echo "check_hit_test_on_binding: grep failed (exit $ec)" >&2
exit 1
