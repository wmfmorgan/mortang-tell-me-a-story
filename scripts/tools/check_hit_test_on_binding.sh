#!/usr/bin/env bash
# Fail when a test expects hitTestOnBinding(...) to be non-null; that is always true.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

pattern='hitTestOnBinding\([^)]*\)[^;]*isNotNull|isNotNull[^;]*hitTestOnBinding\('
hits="$(rg -n -U "$pattern" apps/tell_me_a_story/test --glob '*.dart' 2>/dev/null || true)"
if [ -n "$hits" ]; then
  echo "check_hit_test_on_binding: replace isNotNull with a real hit target:" >&2
  echo "$hits" >&2
  exit 1
fi
echo "check_hit_test_on_binding: no hitTestOnBinding(... isNotNull) assertions in tests"