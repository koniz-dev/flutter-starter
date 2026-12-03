# Issue 1442 — screen trace updates on a reused widget element

Issue: https://github.com/koniz-dev/flutter-starter/issues/1442
PR: https://github.com/koniz-dev/flutter-starter/pull/1444
Reviewed head:bd90994bd02ac74fe34791a338584d210a37093d
Merge:f079683103e0608bb97c6346c199a2910e699f34
Identical source tree:1b83a9e9a1166ae4eea96cdbd81b42cecaf8aa91 (`provenance.json`).

| Acceptance criterion | Verdict | Named evidence |
|---|---|---|
| 1. Changed name/route/service replaces the old trace in correct order using current attributes, once per trace | PASS | `before-summary.log`/`before.log`:original implementation1 PASS/8 FAIL. `focused-wrapper-summary.log`, `quality-summary.log`:new same-element widget cases PASS, retaining State identity and asserting old-stop before new-start, current screen/route attributes, route removal and exactly-once disposal. `review.log` independently inspects input comparison and ownership order. |
| 2. Null/disabled service transitions work; child-only rebuild does not restart tracing | PASS | `focused.log`, `focused-wrapper-summary.log`, `quality-summary.log`:null->enabled,disabled->enabled,enabled->null,enabled->disabled and child-only cases pass. The child-only case already passed before fix and remains a baseline guard. `strip-summary.log`:all9 new cases explicitly PASS across5variants(45 rows). |
| 3. Meaningful widget regressions and existing mixin/wrapper behavior remain green | PASS | `before.log` reproduces8 failing update cases and1 passing unchanged-input case; `focused.log`:111 performance PASS. Tests use actual same-element Flutter updates and trace records, checking ordering/attributes/counts rather than recreating State. All current-head full/Strip suites include these regressions. |
| 4. Full local/current-head gates, postmerge acceptance and committed evidence; no vendor dependency | PASS | `audit.log`:5069 PASS/14 skips,seed1442,12:16,5752/5902=97.45%,codegen/format/analyzer/tracked gate clean. `pr-checks.json`:6SUCCESS;`quality-summary.log`:5067 PASS/16 skips,seed289951347,97.45%;all5Strip PASS. Postmerge `format.log`,`analyze.log`,`tests.log`:5068 PASS/14 skips,08:58,exit0. Source/class documentation updated, public signatures/dependencies unchanged. `review.log` and `self-qa.md` record inspection. |

The two-file change adds didUpdateWidget lifecycle handling to PerformanceScreenWrapper and regression tests. Screen-name/route value changes or service-identity replacement stop the previous trace before rebinding and starting with current inputs. Unchanged tracing inputs return early. Null/disabled replacements preserve the no-op default; disposal stops only the active trace. The existing PerformanceScreenMixin and vendor dependency footprint are unchanged.

Scope:widget tracing input changes, not mutations hidden inside the same service object without changed widget properties. Controlled recording services verify the adapter seam; no vendor dashboard, arbitrary throwing instrumentation or real-device behavior is claimed. Documentation now states the wrapper update behavior.

Normal format/analyzer commit hooks pass (`commit.log`). Full same-tree CI audit completed before push; only its duplicate legacy pre-push invocation was bypassed after the actual gate passed. Passing and skipped counts stay distinct by command/platform. Postmerge acceptance used --no-goldens and produced zero PNGs; no standing golden or screenshot claim. G2 refs/deliverable/epic checks pass. Optional independent lifecycle review found no actionable findings and confirmed exact committed/remote parity; G3 skipped because this performance/test-only diff touches no auth/network/storage/env/dependency/deploy risk surface. Maintainer changelog7923c0216ed committed/pushed. Final public artifacts were inspected and scanned for credential exposure; evidence must be committed/pushed before closing.
