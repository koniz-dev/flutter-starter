# Issue 1456 - NSC and ATS do not cover the app's dart:io traffic

PR 1461 was merged as squash commit d5d0bf3df14 on main and verified on that commit with Flutter 3.50.1.

| Criterion | Artifact |
|---|---|
| 1. `audit.md`, `configuration.md` and `implementation.md` section 6 no longer claim that NSC/ATS block, upgrade or pin the app's traffic. They name the release HTTPS/WSS refusal as the enforcement and scope NSC/ATS to the platform stack. | `doc-greps.log`: every old claim returns no match, and the new statements are listed. |
| 2. The NSC recommendation says plainly that its pins and trust anchors do not affect the app's traffic | `doc-greps.log`: `implementation.md:516` (the section 6 scope note) and `audit.md:251` |
| 3. The `app_config.dart` and `raw_websocket_client.dart` comments are corrected; `check_docs` passes | `doc-greps.log`: the old phrasing is gone and the new lines are shown; `analyze.log` |

The premise is checked in `doc-greps.log`. The release guards depend on release mode and environment only, with no platform gate, so they cover Android and iOS too. The tested SDK's `dart-sdk/lib` has no cleartext or domain-policy hook.

Full suite: `tests.log` (5115 passed, 14 skipped, exit 0). No PNG was produced (`--no-goldens`).
