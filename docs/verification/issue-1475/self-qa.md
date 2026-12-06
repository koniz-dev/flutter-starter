# Self-QA

- Read the guide diff and checked API migration actions against current ApiClient, provider declarations, generator guards and OptimizedImage callback signature. Documentation checker reports zero broken links, mismatched constructors, unresolved symbols or missing test paths.
- Compared pre-release Unreleased notes with the dated section: all retained. The app version matches v5.0.3 (`1.0.0+1`); only starter identity changed.
- Inspected actual audit, acceptance, PR checks, merged tree parity, G2 refs/deliverable/epic results, dry-run and published release records. Each criterion names retrievable evidence in README.
- Format, analyze and tests have actual exit 0. Full audit seed 1475 is nonzero, coverage 97.52%; tracked source tree unchanged. Current-head PR checks are seven SUCCESS results.
- Dry-run output targets the merged commit and exactly matches expected notes. Published release is non-draft/non-prerelease, is latest stable, and its remote tag points to that same main commit; published body equals expected notes.
- No PNGs exist in this issue directory; no criterion relies on standing goldens. No device/store/backend result is inferred from host tests.
- Commit and squash references use Refs, with no automatic closing keyword. Issue remains open until evidence is committed and pushed; one in-progress status and sole assignee koniz-dev are verified by final inspection.
- Final artifact inspection parses JSON, checks every artifact hash and scans credential patterns before committing. This is self-QA, not an independent review.
