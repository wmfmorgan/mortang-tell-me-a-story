#!/usr/bin/env bash
# Fail when apps/*/lib Dart contains TextPainter or a Render* subclass
# that scripts/tools/overbuild-allowlist.txt does not name.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

allowlist="scripts/tools/overbuild-allowlist.txt"
[ -f "$allowlist" ] || { echo "check_overbuild: missing $allowlist" >&2; exit 1; }

allowed="$(sed -e 's/#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' "$allowlist" | grep -v '^$' || true)"

class_re='class[[:space:]]+[A-Za-z_][A-Za-z0-9_]*([[:space:]]*<[^>]*>)?[[:space:]]+extends[[:space:]]+([A-Za-z_][A-Za-z0-9_]*\.)?Render[A-Za-z0-9_]+'

fail=0
scanned=0
while IFS= read -r -d '' file; do
  scanned=$((scanned + 1))
  hit=0
  if grep -qF 'TextPainter' "$file"; then
    hit=1
  elif grep -zqE "$class_re" "$file"; then
    hit=1
  fi
  if [ "$hit" -eq 1 ] && ! printf '%s\n' "$allowed" | grep -Fxq "$file"; then
    echo "check_overbuild: $file: get an architecture ruling or use a built-in widget" >&2
    fail=1
  fi
done < <(find apps -type f -name '*.dart' -path '*/lib/*' -print0 | sort -z)

if [ "$scanned" -eq 0 ]; then
  echo "check_overbuild: no Dart files under apps/*/lib" >&2
  exit 1
fi

[ "$fail" -eq 0 ] || exit 1
echo "check_overbuild: $scanned Dart files under apps/*/lib, allowlist clean"
