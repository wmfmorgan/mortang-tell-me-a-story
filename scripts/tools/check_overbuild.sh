#!/usr/bin/env bash
# Fail when apps/*/lib Dart contains TextPainter or a Render* layout pattern
# that scripts/tools/overbuild-allowlist.txt does not name.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

allowlist="scripts/tools/overbuild-allowlist.txt"
[ -f "$allowlist" ] || { echo "check_overbuild: missing $allowlist" >&2; exit 1; }

allowed="$(sed -e 's/#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' "$allowlist" | grep -v '^$' || true)"

class_re='class[[:space:]]+[A-Za-z_][A-Za-z0-9_]*([[:space:]]*<[^>]*>)?[[:space:]]+extends[[:space:]]+([A-Za-z_][A-Za-z0-9_]*\.)?Render[A-Za-z0-9_]+'
# Looser than class_re: nested generics on Render*, with Render* mixins, mixin on Render*.
loose_re='(extends[[:space:]]+([A-Za-z_][A-Za-z0-9_.]*\.)?Render[A-Za-z0-9_]+(<|[[:space:];{])|with[[:space:]]+([A-Za-z_][A-Za-z0-9_.]*\.)?Render[A-Za-z0-9_]+|with[[:space:]]+[A-Za-z_][A-Za-z0-9_]*Mixin[^;{]*\bRender[A-Z]|\bmixin[[:space:]]+[A-Za-z_][A-Za-z0-9_]*[[:space:]]+\bon\b[[:space:]]+([A-Za-z_][A-Za-z0-9_.]*\.)?Render[A-Za-z0-9_]+)'

file_hits() {
  local file=$1
  grep -qF 'TextPainter' "$file" && return 0
  grep -zqE "$class_re" "$file" && return 0
  grep -zqE "$loose_re" "$file" && return 0
  return 1
}

fail=0
scanned=0
while IFS= read -r -d '' file; do
  scanned=$((scanned + 1))
  if file_hits "$file" && ! printf '%s\n' "$allowed" | grep -Fxq "$file"; then
    echo "check_overbuild: $file: get an architecture ruling or use a built-in widget" >&2
    fail=1
  fi
done < <(find apps/*/lib -name '*.dart' -print0 | sort -z)

if [ "$scanned" -eq 0 ]; then
  echo "check_overbuild: no Dart files under apps/*/lib" >&2
  exit 1
fi

while IFS= read -r path; do
  [ -n "$path" ] || continue
  if [ ! -f "$path" ]; then
    echo "check_overbuild: allowlist missing $path" >&2
    fail=1
    continue
  fi
  if ! file_hits "$path"; then
    echo "check_overbuild: allowlist stale $path (no TextPainter or Render pattern)" >&2
    fail=1
  fi
done <<< "$allowed"

[ "$fail" -eq 0 ] || exit 1
echo "check_overbuild: $scanned Dart files under apps/*/lib, allowlist clean"
