# Audit 2026-12-05 — baseline and reproduced findings

Baseline bf884a04ebd135d644d425253c3746fa33d62a84. This user-requested cycle samples recent fixes, security/network lifetime, generated features/tooling, shared/UI helpers and documentation. Read-only lanes are deduped and reproduced by the owning session before filing. It is not exhaustive verification.

Confirmed: two P2 findings (cache clear overlapping a write; generated notifier overlapping same-session loads) and five P3 items (dangling feature path preflight; invalid lazy-loader example; no-op helper API wording; ignored AccessibleImage.fit; endOfDay microsecond precision). No P0/P1 found. One tasks mutation/session suspicion was withdrawn after an actual passing provider probe; it is not a finding.

root-confirmed.log records independent root reproduction of both P2 cases (0PASS/2FAIL). root-fit.log independently reproduces ignored fit (1FAIL); date-probe.log shows a last-microsecond timestamp after its own endOfDay; lazy-before.log records analyzer undefined_function for the published await import example; dangling-before.json records early-failure exit1 after15 library paths were already created. Utility no-op behavior is read directly from the functions and their only docs/tests consumers. The lane reports provide source lines, criteria and scope limits.

Probe snapshots preserve actual code used, including local temporary fixture paths. generated-race-probe.dart relies on the rendered template fixture named in the tooling report; final filed-issue regressions will provide durable standalone repro coverage. SDK3.50.1/Dart3.14.0 from the repository's tested release. No production backend, store, physical-device or cross-user privacy exploit is claimed.

Per the maintainer audit stop rule, this cycle produces no P0/P1 and will not trigger another deep audit automatically. Findings filed as1467(cache),1468(generated request order),1469(P3 checklist); they remain to be fixed before concluding this request.

Required manual verification for1468 exposed one additional pre-existing P2: the post-rename/post-strip smoke still greps the literal title removed by baseline PR1466. Actual renamed full suite and Mason generated-feature tests pass before the obsolete assertion stops post-strip checks. Filed1472; see post-strip-title-before.log. This is a reproduced verification finding, not another deep audit cycle. Updated priority:1467 completed,1468 active,1472 next,1469 P3 last.
