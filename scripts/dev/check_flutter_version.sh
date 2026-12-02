#!/usr/bin/env bash
# Reads the tested SDK source used by local setup and the CI setup action.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
VERSION_FILE="$ROOT/.github/flutter-version"

if [ ! -r "$VERSION_FILE" ]; then
  echo "Missing tested Flutter version: $VERSION_FILE" >&2
  exit 1
fi
TESTED_FLUTTER=$(tr -d '\r' < "$VERSION_FILE")
if ! [[ "$TESTED_FLUTTER" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo 'The tested Flutter version must be one exact x.y.z release.' >&2
  exit 1
fi

if [ "$#" -eq 1 ] && [ "$1" = --print ]; then
  printf '%s\n' "$TESTED_FLUTTER"
  exit 0
fi
if [ "$#" -ne 0 ]; then
  echo 'Usage: scripts/dev/check_flutter_version.sh [--print]' >&2
  exit 2
fi

SDK_DESCRIPTION=$(flutter --version)
ACTIVE_FLUTTER=$(printf '%s\n' "$SDK_DESCRIPTION" | awk '$1 == "Flutter" {print $2; exit}')
if [ "$ACTIVE_FLUTTER" != "$TESTED_FLUTTER" ]; then
  echo "Expected Flutter $TESTED_FLUTTER from .github/flutter-version; active SDK is ${ACTIVE_FLUTTER:-unrecognized}." >&2
  echo 'Install that release and put its bin directory first on PATH, then rerun this check.' >&2
  exit 1
fi
echo "Flutter $ACTIVE_FLUTTER matches the tested SDK."
