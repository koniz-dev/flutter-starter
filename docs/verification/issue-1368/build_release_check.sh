#!/bin/bash
# Extracts the fingerprint check from the build_release.sh recipe in
# docs/guides/security/implementation.md - from "# Pinning is on by default"
# up to the `case "$BUILD_TYPE"` line - and runs it under `set -euo pipefail`
# against each API_SSL_FINGERPRINTS value below, with the shell given as $1
# (macOS /bin/bash is 3.2).
set -u
shell=${1:-/bin/bash}
doc=/Users/nguyenanhkiet/Playground/flutter-starter/docs/guides/security/implementation.md
fragment=$(mktemp)
{
  echo 'set -euo pipefail'
  awk '/^# Pinning is on by default in staging and production/{on=1} /^case "\$BUILD_TYPE" in/{on=0} on' "$doc"
  echo 'echo "accepted: $pinned fingerprint(s)"'
} > "$fragment"
echo "shell: $shell ($("$shell" --version | head -1))"
echo "--- fragment ---"; cat "$fragment"; echo "--- cases ---"
good=$(printf 'ab%.0s' $(seq 32))
colons=$(printf 'AB:%.0s' $(seq 31))AB
run() {
  local label=$1 value=$2 want=$3
  out=$(API_SSL_FINGERPRINTS="$value" "$shell" "$fragment" 2>&1); code=$?
  if { [ "$want" = ok ] && [ $code -eq 0 ]; } || { [ "$want" = refuse ] && [ $code -ne 0 ]; }; then v=PASS; else v=FAIL; fi
  printf '%s  %-40s exit=%s  %s\n' "$v" "$label" "$code" "$out"
}
run 'one lowercase hex fingerprint' "$good" ok
run 'colon-separated uppercase' "$colons" ok
run 'two, with spaces around' " $good , $colons " ok
run 'unset' '' refuse
run 'only commas' ',,' refuse
run 'whole openssl line' "SHA256 Fingerprint=$colons" refuse
run 'SHA-1 (40 hex)' "$(printf 'a%.0s' $(seq 40))" refuse
run 'one good, one bad' "$good,not-a-fingerprint" refuse
run '65 hex digits' "${good}a" refuse
run 'space inside the value' "${good:0:32} ${good:32}" refuse
rm -f "$fragment"
