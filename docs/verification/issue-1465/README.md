# Issue 1465 - P3 findings from the fifth audit cycle

PR 1466 was merged as squash commit bf884a04ebd on main and verified on that commit with Flutter 3.50.1, goldens included.

| Box | Artifact |
|---|---|
| adding-features `dart fix` command | `adding-features.md` at bf884a04ebd: one `dart fix` per directory |
| `--remove-bricks` docs | `tool/README.md` and the strip tool header at bf884a04ebd |
| No `assets/.env` request on web | `focused-tests.log`: `an undeclared .env is never requested` (it fails on the old `EnvConfig`) and `a declared .env is still loaded` |
| Browser test runs nowhere | testing guide "Run the browser tests" and the `ssl_pinning_web_test` header, documenting it as manual |
| Plural min-length messages | `focused-tests.log`: `min_length_plural_test` (en 1 character; ar dual, 3-10, 11+) |
| Spanish variety and casing | `app_es.arb` at bf884a04ebd. The pre-merge reviewer confirmed it is consistently Peninsular. |
| One "feature flag" term per locale | `app_es/vi/ar.arb` `featureFlags*` keys; `focused-tests.log` (debug screen) |
| Screen-reader state words | `app_vi.arb` `focusedOn`; vi/es `stateDisabled` |
| Unread ARB keys | `focused-tests.log`: `every key in app_en.arb has a reader in the project`, which fails on the old ARB (checked before merge) |
| "Sign in" in English | `app_en.arb`; auth tests; the six login goldens, regenerated and opened (`cold_start_no_session.png` checked here: a two-word title and button, layout intact; wording is pinned by `find.text`, not by the Ahem golden) |
| Translator descriptions, vi/ar date labels, vi metadata | `app_en.arb` descriptions; `app_vi.arb` / `app_ar.arb` at bf884a04ebd |
| Smaller wording, app title, debug time | ar and vi strings; `onGenerateTitle` in `main.dart` (mirrored in the golden); `focused-tests.log`: `Updated: 12:30 PM`. Debug chips: struck, because they show developer data on a debug-only screen. |
| Redirect hardening | `focused-tests.log`: dot-segment and parent-segment `//host` cases (both fail on the old sanitizer). The G3 pass probed 34 bypass shapes, and none changed origin. |

Full suite: `tests.log` (5135 passed, 14 skipped, exit 0). Goldens: `goldens.log` (13 passed). `goldens-checksums.txt`: every PNG here equals a golden in the repository. Diff images left over from a pre-update local run were removed.
