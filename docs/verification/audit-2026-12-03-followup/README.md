# Follow-up assessment — 2026-12-03

Baseline:9766b15102ecef5bb09e730034b1f12f08ad4456; clean tracked main; tested Flutter3.50.1/Dart3.14.0. This is a targeted source and adversarial-probe review, not a claim of exhaustive verification.

The intended product is one configurable Flutter starter: usable offline, Clean Architecture, replaceable external services, fail-closed release configuration, removable samples, and reproducible developer/CI workflows. Read README, architecture hub/stack/contracts map, composition/storage/auth wiring, configuration, realtime lifecycle, logging, performance wrappers, and the existing tests. Previous current-tree CI/acceptance and actual native/scaffold outcomes remain recorded in issues1424/1439; they were not rerun and relabelled as new audit runs.

Recent fixes materially improve those goals: live alternate HTTP/storage startup seams, real auth and native sample flows, pinned primary SDK with separate stable canary, and actual manual/Mason adoption proof. No architectural rewrite or new vendor dependency is justified by this review.

Two remaining findings were reproduced by `probes.dart` against the baseline. Run `flutter test --reporter expanded .git/codex-issue-work/audit-20261203/review_probe_test.dart` after copying the probe there. `probes.log` records3 test failures: (1) an already-established mocked channel delivers old-context-message after disconnect; (2) a pinned HttpClient supplied by the policy is never closed; (3) updating a PerformanceScreenWrapper element from catalog to checkout starts only catalog. Controlled channel/service seams isolate the lifecycle failures; this does not claim an observed cross-user leak in the default session-scoped provider.

The realtime findings share one cleanup mechanism and become one issue; wrapper widget updates become a separate issue. Both are P2 functional/lifecycle gaps. Real-device security, vendor dashboards, store signing and live-backend compatibility remain adopter verification limits, not newly discovered defects. No high-stakes external/security-compliance claim is made.
