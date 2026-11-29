#!/usr/bin/env bash
# Runs the origin/main checker and this branch's checker on one fixture repo
# holding the three blind spots the issue names.
set -u
R="$1"; W="$(mktemp -d)"
mkdir -p "$W/old" "$W/new"
for f in check_docs.dart doc_signatures.dart doc_symbols.dart doc_env_runs.dart doc_dart_defines.dart doc_test_paths.dart doc_fences.dart; do
  git -C "$R" show "origin/main:tool/$f" > "$W/old/$f"
  cp "$R/tool/$f" "$W/new/$f"
done
F="$W/repo"; mkdir -p "$F"; cd "$F"; git init -q
mkdir -p docs ios/Runner .github test lib/core/config
echo '# Index' > docs/index.md
cp "$R/lib/core/config/dart_defines.dart" lib/core/config/
echo '[x](gone.md)' > ios/Runner/README.md
echo '[x](gone.md)' > .github/PULL_REQUEST_TEMPLATE.md
printf '```bash\nflutter test test/gone_test.dart\n```\n' > test/README.md
printf '```bash\nflutter run --dart-define=NOT_A_KEY=1\n```\n' > CONTRIBUTING.md
cp CONTRIBUTING.md CLAUDE.md
git add -A
for side in old new; do
  for flag in --links --test-paths --dart-defines; do
    out="$(dart --packages="$R/.dart_tool/package_config.json" "$W/$side/check_docs.dart" "$flag" 2>&1)"
    echo "== $side $flag: exit $?"
    printf '%s\n' "$out" | sed 's/^/   /'
  done
done
rm -rf "$W"
