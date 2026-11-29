# Issue 1425 verification

Issue: https://github.com/koniz-dev/flutter-starter/issues/1425

Merged PR: https://github.com/koniz-dev/flutter-starter/pull/1428

Merged commit: `9ed8d0e0f7ac5a4f29aee61831c4f2547b330068`.

The README, contribution guide and three testing/coverage guides now describe the actual CI scopes consistently. No Dart or workflow source changed.

## Acceptance criteria

| Criterion | Result | Evidence |
| --- | --- | --- |
| 1. Distinguish code-affecting and docs-only PRs | PASS | `documented-scope.md` quotes the merged README. `ci-jobs.json` records the real docs-only run: markdown-reading tests succeeded while format, analysis, full tests and coverage steps were skipped. `before.log` records the contradictory original wording and the workflow. |
| 2. Distinguish the local audit from CI | PASS | `documented-scope.md` explicitly lists the default audit checks and CI's three additions: randomized ordering, coverage floor and tracked-tree verification. The contribution and testing guides were updated in the same PR. |
| 3. Golden and native E2E scope is explicit | PASS | `documented-scope.md` states goldens are opt-in and E2E is manual/weekly, separate from per-PR host tests; the testing summary also describes the template-only schedule guard. |
| 4. Documentation checker and markdown-reading regressions pass | PASS | `docs.log` reports documentation checks passed. `ci-jobs.json` records the successful markdown-reading step. `audit.log` records 4,979 host tests passed / 14 skipped before the PR; post-merge `tests.log` records the same counts and exit 0. |

## Scope and provenance

All seven actual PR checks succeeded (`pr-checks.json`). The five Strip jobs skipped their internal analyze/test steps for this Markdown-only change (`strip-jobs.json`); their green status is not proof that a strip ran. CI collected no coverage for this docs-only run.

The reviewed PR head and merged source have identical Git trees (`provenance.json`), and `pr.json` records the merge. Before pushing, the local audit ran with `AUDIT_SKIP_CODEGEN=1` because no annotated source changed; normal pre-commit checks ran (`commit.log`). The duplicate pre-push host suite was omitted after the complete audit of the same committed tree.

After merge, `run_acceptance.sh 1425 --no-goldens` passed format, analysis and the complete host suite (`acceptance-run.log`, `format.log`, `analyze.log`, `tests.log`). The issue-ref, deliverable and epic-coverage guards also passed in their named logs. The changelog entry is on `maintainers`.

## Self-QA

The implementing session compared the changed prose with the workflow's actual path filter and step conditions, inspected the named artifacts and mapped every acceptance criterion above. Independent pre-merge review is exempt for docs-only changes; this is a self-QA verdict. The security phase is skipped because the diff contains only documentation of existing behavior.

No golden layer ran and no standing PNG was copied. No criterion rests on screenshots or requires human UAT. Closing preserves the single `status:in-progress` label as the lifecycle record.
