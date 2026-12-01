#!/usr/bin/env bash
# Non-platform quality gate: env asset guard, generated code up to date,
# format (scoped), analyze, unit/widget tests.
# Does not run Android/iOS/Web builds or Patrol E2E.
#
# Usage: ./scripts/dev/audit_template.sh [flutter test arguments]
#        ./scripts/dev/audit_template.sh --ci [--seed <random|1..4294967295>]
#
#   AUDIT_SKIP_CODEGEN=1  skip the generated-code check. It runs build_runner,
#                         which is the slowest step; skip it only when no
#                         annotated source (Freezed, json_serializable,
#                         Riverpod) changed.
#
# --ci also installs dependencies, collects full-library coverage, randomizes
# tests, enforces the shared total floor and requires unchanged tracked files.
# Run it on a clean committed tree, with the same SDK as CI. It always runs
# codegen and the full suite; extra flutter test arguments are default-mode only.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$ROOT"

AUDIT_CI_MODE=false
AUDIT_SEED=random
if [ "${1:-}" = --ci ]; then
  AUDIT_CI_MODE=true
  shift
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --seed)
        if [ "$#" -lt 2 ]; then
          echo '--seed needs random or a positive 32-bit unsigned integer.' >&2
          exit 2
        fi
        AUDIT_SEED="$2"
        shift 2
        ;;
      --help)
        echo 'Usage: ./scripts/dev/audit_template.sh --ci [--seed <random|1..4294967295>]'
        echo 'Requires a clean committed tree and the CI SDK; always runs codegen and the full suite.'
        exit 0
        ;;
      *)
        echo "Unknown --ci argument: $1. Only --seed <random|1..4294967295> is supported." >&2
        exit 2
        ;;
    esac
  done
  if [ "$AUDIT_SEED" != random ]; then
    if ! [[ "$AUDIT_SEED" =~ ^[0-9]+$ ]] ||
       ! awk -v seed="$AUDIT_SEED" 'BEGIN { exit !(seed > 0 && seed <= 4294967295) }'; then
      echo '--seed needs random or a positive 32-bit unsigned integer (1..4294967295).' >&2
      exit 2
    fi
  fi
  if [ "${AUDIT_SKIP_CODEGEN:-}" = 1 ]; then
    echo '--ci always checks codegen; unset AUDIT_SKIP_CODEGEN.' >&2
    exit 2
  fi
fi

# A SHA-256 tool: shasum on macOS, sha256sum on most Linux images. Without
# either, both hash lists came out empty and the generated-code check passed
# whatever build_runner rewrote, so it is required.
if command -v shasum >/dev/null 2>&1; then
  sha256=(shasum -a 256)
elif command -v sha256sum >/dev/null 2>&1; then
  sha256=(sha256sum)
else
  echo "❌ Neither shasum nor sha256sum is installed; the generated-code check needs one." >&2
  exit 1
fi

# Content hashes of every generated file in the working tree, tracked or not.
# A tracked file deleted from the working tree (removed to regenerate it, or by
# build_runner -d) is listed by ls-files but has nothing to hash: it is left
# out, so the comparison reports it rather than the hash tool failing.
generated_hashes() {
  git ls-files -z --cached --others --exclude-standard -- '*.g.dart' '*.freezed.dart' |
    sort -z -u |
    while IFS= read -r -d '' file; do
      if [ -f "$file" ]; then printf '%s\0' "$file"; fi
    done |
    xargs -0 "${sha256[@]}"
}

audit_require_clean_tree() {
  local dirty
  dirty=$(git status --porcelain --untracked-files=no)
  if [ -n "$dirty" ]; then
    echo '--ci requires unchanged tracked files (including the index):' >&2
    echo "$dirty" >&2
    exit 1
  fi
}

if [ "$AUDIT_CI_MODE" = true ]; then
  audit_require_clean_tree
  echo '==> flutter pub get'
  flutter pub get
  audit_require_clean_tree
fi

echo "==> env asset guard"
dart run tool/check_env_assets.dart

if [ "${AUDIT_SKIP_CODEGEN:-}" = "1" ]; then
  echo "==> generated code (skipped: AUDIT_SKIP_CODEGEN=1)"
else
  echo "==> generated code (build_runner build -d)"
  # Compared against the working tree, not HEAD: freshly regenerated files
  # that are not committed yet are not drift.
  before="$(generated_hashes)"
  dart run build_runner build -d >/dev/null
  after="$(generated_hashes)"
  if [ "$before" != "$after" ]; then
    echo "build_runner rewrote generated files; they did not match their sources:" >&2
    diff <(printf '%s\n' "$before") <(printf '%s\n' "$after") |
      sed -n 's/^[<>] [0-9a-f]*  //p' | sort -u | sed 's/^/  /' >&2 || true
    echo "The regenerated files are now in the working tree; review and commit them." >&2
    exit 1
  fi
  echo "Generated code matches its sources."
fi

if [ "$AUDIT_CI_MODE" = true ]; then
  drift=$(git status --porcelain -- '*.g.dart' '*.freezed.dart')
  if [ -n "$drift" ]; then
    echo 'Generated files differ from the committed tree:' >&2
    echo "$drift" >&2
    exit 1
  fi
fi

echo "==> format ($("$SCRIPT_DIR/format_dart.sh" --print-paths))"
"$SCRIPT_DIR/format_dart.sh" --check
echo "==> flutter analyze"
flutter analyze
echo "==> flutter test"
if [ "$AUDIT_CI_MODE" = false ]; then
  flutter test "$@"
  exit
fi

# shellcheck source=scripts/test/quality_gate_config.sh
source "$ROOT/scripts/test/quality_gate_config.sh"
AUDIT_TEST_LOG=$(mktemp "${TMPDIR:-/tmp}/flutter-starter-audit.XXXXXX")
audit_ci_cleanup() {
  rm -f "$AUDIT_TEST_LOG" "$ROOT/test/coverage_helper_test.dart"
}
trap audit_ci_cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
dart run tool/coverage_helper.dart
set +e
flutter test --coverage --timeout=5m --test-randomize-ordering-seed "$AUDIT_SEED" \
  2>&1 | tee "$AUDIT_TEST_LOG"
AUDIT_TEST_STATUS=${PIPESTATUS[0]}
set -e
AUDIT_ACTUAL_SEED=$(grep -o -m1 'test-randomize-ordering-seed=[0-9]*' "$AUDIT_TEST_LOG" | cut -d= -f2 || true)
echo "Test order seed: ${AUDIT_ACTUAL_SEED:-unknown}"
if [ "$AUDIT_ACTUAL_SEED" = 0 ]; then
  echo 'Seed 0 disables shuffling; --ci needs a nonzero seed. Retry with --seed 1 or random.' >&2
  if [ "$AUDIT_TEST_STATUS" -ne 0 ]; then exit "$AUDIT_TEST_STATUS"; fi
  exit 1
fi
echo "Reproduce: ./scripts/dev/audit_template.sh --ci --seed ${AUDIT_ACTUAL_SEED:-$AUDIT_SEED}"
if [ "$AUDIT_TEST_STATUS" -ne 0 ]; then
  exit "$AUDIT_TEST_STATUS"
fi
echo '==> total line coverage'
"$ROOT/scripts/test/test_coverage.sh" --no-test --min="$COVERAGE_MIN_TOTAL"
echo '==> tracked files are unchanged'
audit_require_clean_tree
