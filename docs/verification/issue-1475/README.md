# Starter v6.0.0 release — issue 1475

Published stable/latest release: https://github.com/koniz-dev/flutter-starter/releases/tag/v6.0.0

PR 1476 merged as `9c53c4c31667de115a37f7ff7d18d47af9640011`. Its tree `bcabba6ab535cbfe8691e397ea5108e56f224b25` is identical to locally audited PR head `db228303465c3b238986dfefdb47d0f18a7f7496`. Remote tag and origin/main point to that same merge commit. See [provenance](provenance.json) and [published release verification](published-release.json).

| Acceptance criterion | Result | Inspected evidence |
|---|---|---|
| 1. v6 marker and migration actions | PASS | [Upgrade guide diff](migration-guide.diff), [documentation checks](docs.log) and tagged guide linked from release notes |
| 2. Dated notes retained; app version unchanged | PASS | [Content comparison](release-content-verification.json), [release notes](release-notes.expected.md); maintainer commit f5cfdc48f9218c548d4180eabccd17415c18b23b |
| 3. Green merged PR, full local audit and post-merge acceptance | PASS | [PR checks](pr-checks.json), [audit](audit.log), [audit exit status](audit-status.json), [format](format.log), [analyzer](analyze.log), [tests](tests.log), [acceptance exit status](acceptance-status.json) |
| 4. Dry-run succeeded before publish on exact commit | PASS | [Dry-run output](release-dry-run.log), [comparison](dry-run-verification.json), [publication output](release-publish.log) |
| 5. Stable published release, matching notes and remote tag | PASS | [Release verification](published-release.json) records non-draft/non-prerelease publication, latest stable, notes equality, remote tag and commit |

Full local audit: 5,162 passed, 14 skipped, seed 1475; coverage 5,832/5,980 = 97.52%, above 94%. Tracked files unchanged. Post-merge acceptance: 5,161 passed, 14 skipped; format/analyze/tests exit 0. The full audit imports one additional coverage helper test, removed afterward.

The documentation-only PR CI ran 978 Markdown/tooling-reader tests, 2 skipped. The five Strip jobs reported their documentation-only skip path; this is not a claim that CI ran five full stripped suites. Full local audit and post-merge host acceptance provide the full-suite results. See [CI job metadata](ci-quality-jobs.json), [CI output](ci-quality.log), [Strip metadata](ci-strip-jobs.json).

Self-QA ran; see [checklist](self-qa.md). Independent pre-merge surface review and G3 are exempt for the one Markdown-file diff. No visual criterion: `--no-goldens`, zero PNGs, no standing goldens copied or cited. No new real-device, backend, vendor or store validation is claimed. Main remains an adopter template; evidence and maintainer process stay on their orphan branches.
