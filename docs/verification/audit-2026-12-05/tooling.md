# Tooling audit lane — 2026-12-05

Baseline: `bf884a04ebd135d644d425253c3746fa33d62a84`. Read-only lane; no tracked file changes and no issues filed. Reviewed the fixes since f079683103e through PR1466, recent closed audit lists1465/1463/1457 and focused feature generation/CI/release paths. This samples those surfaces and does not assert exhaustive coverage.

## Confirmed P2 — generated feature requests can finish out of order

- Paths: `bricks/feature_clean/__brick__/lib/features/{{feature_name}}/presentation/providers/{{feature_name}}_provider.dart:27-36`; same body in `scripts/dev/create_feature.sh:223-233` and `scripts/dev/create_feature.ps1:220-230`.
- Generated `load(id)` guards only session epoch/disposal after awaiting. Two loads in the same session both retain permission to publish. A slow older response overwrites the entity/error belonging to the most recent request.
- Actual lightweight probe: render the real brick's lib templates for `audit_probe`/`AuditProbe` into a temporary directory; rebase only generated-feature import URIs to those files, keeping the app core/package imports untouched. Run one Flutter test with a controlled remote. Start old then new; complete new and assert state `new` (passes), then complete old and assert state still `new` (fails:actual `old`).
- Actual outcome:0 PASS/1 FAIL in `/tmp/flutter-starter-audit-20261205-race.log`. Rendered fixture/probe remains at the directory named in `/tmp/flutter-starter-audit-20261205-race-root.txt`; no full suite run. The probe itself is `race_test.dart` there.
- Distinct from1454: that fixed session replacement; this occurs within one unchanged epoch. `test/features/tasks/presentation/providers/tasks_provider_test.dart:1018+` already teaches/asserts that a slow earlier reload cannot land after a newer one.
- Suggested epic:`epic:tooling-ci`. Criterion: all three generators retain only the latest load's success/error, even when an earlier load settles later; generated regression proves both success/error races while keeping session-reset/disposal guards and generator parity. A request generation counter or keyed provider is a valid approach; no architecture rewrite needed.

## Confirmed P3 — dangling feature path bypasses shell preflight and leaves partial output

- Path:`scripts/dev/create_feature.sh:31` checks only `[ -e path ]`. A dangling `test/features/probe` symlink is not -e, so generation starts; the mkdir list creates15 lib directories, then fails at the test path.
- Reproduced on an isolated copy of the actual script, with no Dart/Flutter stub or package setup required. Output:exit1,stdout `Creating feature: probe`,stderr `mkdir: test/features/probe: No such file or directory`;15 paths created below lib; original symlink still exists.
- The brick already refuses this exact case in `bricks/feature_clean/hooks/input_rules.dart:existingFeatureProblem` with `followLinks:false`, pinned by `brick_input_rules_test.dart`'s dangling-link case. The POSIX script does not uphold the same before-any-output refusal.
- P3 list criterion: a dangling lib/test feature path is rejected before creating any output path; test against a dangling test path (reveals partial lib creation), and preserve normal existing-feature refusal. PowerShell `Test-Path` behavior was not executed here; inspect its parity before changing it.

## Checks and limits

- No P0/P1 finding identified in this lane.
- Existing browser-only SSL test is explicitly documented as manual now; not refiled.
- Desktop naming/PWA choices explicitly accepted by prior audit not refiled.
- No production backend, store signing, vendor SDK or real-device claim; not treated as missing repo verification.
- No source edits, full Flutter audit or issue filing. The only runtime work was one isolated generated-provider test and one isolated shell preflight probe.
