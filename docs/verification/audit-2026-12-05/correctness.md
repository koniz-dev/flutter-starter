# Correctness/shared/UI audit lane — 2026-12-05

Baseline: `bf884a04ebd135d644d425253c3746fa33d62a84`.
Read-only source review plus three focused probes; no production/test/doc tracked edits, no issues filed and no full Flutter suite run. Reviewed recent closed audit issue bodies 1465,1463,1457,1447 to dedupe. Sources sampled: tasks provider/repository/datasource session/mutation behavior, shared pagination/image/accessibility widgets, localization providers/service/formatters, string/date extensions and corresponding tests/docs.

No P0/P1/P2 finding confirmed by this lane. Two P3 public-helper findings are appropriate for the audit's grouped P3 list.

## P3 — AccessibleImage accepts a fit option that never affects rendering

- Source: `lib/shared/accessibility/accessibility_widgets.dart:261` constructor, `:280` field, `:289` build.
- `fit` occurs only in its constructor and declaration. Build wraps the arbitrary image widget directly in SizedBox and semantics; it never applies the requested BoxFit.
- Existing `test/shared/accessibility/accessibility_widgets_test.dart:542` test titled `should apply fit when provided` only asserts a SizedBox and Icon exist; it never observes fit behavior.
- Repro: `.git/codex-issue-work/audit-20261205/accessible_fit_probe_test.dart` (ignored) changes BoxFit.contain to BoxFit.cover with the same square child and a100x50 output box, then compares the painted child rectangle. Both modes paint `Rect.fromLTRB(350.0,275.0,450.0,325.0)`; expectation that fit changes geometry fails. Output: `/tmp/flutter-starter-audit-20261205-accessible-fit-probe.log` (0pass/1fail).
- Mechanism gap: a configuration parameter is silently ignored, contrary to its public purpose. No app-specific backend/device needed. Current repository consumers are docs/tests, hence P3 rather than a demonstrated production-screen break.
- Criterion: either honor the explicit fit option while preserving null/default behavior and the existing single/decorative semantics, or remove/document the unused public option with any required compatibility note. Replace the vacuous test with an assertion on resulting paint geometry or fitting behavior; contain and cover in a non-square target must differ for a square source.

## P3 — endOfDay excludes the final999microseconds of the named day

- Source: `lib/shared/extensions/datetime_extensions.dart:43-45` uses DateTime(...23,59,59,999) without the microsecond argument.
- Repro: `/tmp/flutter-starter-audit-20261205-date-probe.dart` imports only the pure extension file and prints `lastInstant=2026-12-05 23:59:59.999999Z endOfDay=2026-12-05 23:59:59.999Z excluded=true` (`/tmp/flutter-starter-audit-20261205-date-probe.log`). A date within its own calendar day reports `isAfter(endOfDay)`.
- Existing extension/DST tests lock in `.999000`, never exercising microsecond precision. `docs/api/examples/common-patterns.md:270` teaches this public helper. No current lib consumer beyond its declaration, so P3.
- Criterion: endOfDay reaches the last representable microsecond of the receiver's UTC/local day, or explicitly defines a different boundary with guidance that avoids excluding values in date filters. Prefer a calendar next-day boundary minus1microsecond or equivalent correct construction; tests cover UTC and local last-microsecond inclusion and keep DST/zone semantics green.

## Withdrawn candidate — late tasks mutation failure after session change

Source suspicion: create/update/delete/toggle continuations check ref.mounted without the explicit epoch equality used in taskById. A controlled real ProviderContainer probe advances sessionEpochProvider while deleteTask is awaiting a mocked use case, confirms the notifier instance is reused, then completes the old operation with CacheFailure('OLD_SESSION_FAILURE'). It PASSES: `NEW_SESSION_ERROR=null` after settlement. Current Riverpod/ref lifecycle prevents this trigger contaminating fresh TasksState. Do not file from this suspicion or claim cross-user storage leakage.

Probe: `.git/codex-issue-work/audit-20261205/task_session_probe_test.dart`; log `/tmp/flutter-starter-audit-20261205-task-session-probe.log` (1pass). Native task datasource mutation/wipe serialization was also inspected, but no broader security guarantee is inferred from this one negative probe.

## Other limits

OptimizedListView's callback-only context changes were considered but not filed: callers can use normal widget keys for a new query/data context, while callback identity can change on routine parent rebuilds; no promised behavior violation was established. No real-device accessibility announcement, vendor adapter, backend or store guarantee is claimed. All focused Flutter processes for this lane finished before parent requested shared-cache exclusivity.
