#!/usr/bin/env bash
set -u
S="$1"; OUT="$2"
REPO=/Users/nguyenanhkiet/Playground/flutter-starter
P=$REPO/.dart_tool/package_config.json
cd "$S"
rm -rf v_*
echo "main $(git -C $REPO rev-parse --short HEAD)" > "$OUT"
for v in remove-tasks remove-feature-flags both; do
  d="$S/v_$v"; mkdir "$d"
  git -C $REPO archive HEAD | tar -x -C "$d"
  flag=""; [ "$v" != both ] && flag="--$v"
  cd "$d"
  git init -q && git add -A && git -c core.hooksPath=/dev/null -c user.name=f -c user.email=f@x.invalid commit -qm b
  {
    echo "== dart run tool/strip_sample_features.dart --apply $flag"
    dart --packages=$P tool/strip_sample_features.dart --apply $flag > strip.log 2>&1
    echo "strip exit $?"
    grep -E "localization|Strip complete|Could not" strip.log
    echo "changed l10n files:"; git status --short lib/l10n
    keys=$(git diff lib/l10n/app_en.arb | grep -E '^-  "[a-zA-Z]' | sed -E 's/^-  "([^"]+)".*/\1/' | tr '\n' ' ')
    echo "keys removed from app_en.arb ($(echo $keys | wc -w | tr -d ' ')): $keys"
    left=0
    for k in $keys; do
      for f in lib/l10n/app_*.arb; do grep -qE "\"@?$k\"" "$f" && { echo "LEFT $k in $f"; left=1; }; done
      for f in lib/l10n/app_localizations*.dart; do grep -qE "String (get )?$k\b" "$f" && { echo "LEFT getter $k in $f"; left=1; }; done
    done
    echo "removed keys still in any ARB or generated file: $left"
    flutter pub get --offline > /dev/null 2>&1
    echo "flutter analyze: $(flutter analyze 2>&1 | tail -1)"
  } >> "$OUT"
  cd "$S"
done
