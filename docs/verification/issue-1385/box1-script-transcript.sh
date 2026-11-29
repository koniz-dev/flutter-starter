#!/bin/bash
E=/Users/nguyenanhkiet/Playground/flutter-starter-evidence/docs/verification/issue-1385
W=$(mktemp -d); mkdir -p "$W/coverage"
gen(){ awk -v c="$1" -v t="$2" 'BEGIN{print "SF:lib/features/auth/domain/a.dart"; for(i=0;i<t;i++) printf "DA:%d,%d\n", i+1, (i<c?1:0); print "end_of_record"}' > "$W/coverage/lcov.info"; }
{
echo "# main $(git rev-parse --short HEAD); 24b207a2514 = main before #1417"
for rev in 24b207a2514 HEAD; do
  git show "${rev}:scripts/test/calculate_layer_coverage.sh" > "$W/calculate_layer_coverage.sh"
  git show "${rev}:scripts/test/test_coverage.sh" > "$W/test_coverage.sh"
  echo; echo "== ${rev}: 1999/2000 domain lines: calculate_layer_coverage.sh --github-output (domain= line; coverage.yml target 100)"
  gen 1999 2000; bash "$W/calculate_layer_coverage.sh" --github-output "$W/coverage/lcov.info" | grep '^domain='
  echo "== ${rev}: 187991/200000 = 93.9955%: test_coverage.sh --no-test --min=94"
  gen 187991 200000
  (cd "$W" && bash "$W/test_coverage.sh" --no-test --min=94 > out.txt 2>&1; echo "exit: $?" >> out.txt; sed 's/\x1b\[[0-9;]*m//g' out.txt | grep -E 'Coverage:|threshold|exit:')
done
} > "$E/box1-script-transcript.txt" 2>&1
rm -rf "$W"
