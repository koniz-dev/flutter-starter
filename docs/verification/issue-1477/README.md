# Bounded audits and fix completion — issue 1477

This work batch contains only issue 1477. Six maintainer Markdown documents changed; main and published v6.0.0 remain at `9c53c4c31667de115a37f7ff7d18d47af9640011`. Maintainer source and remote commit are recorded in [provenance](provenance.json).

| Acceptance criterion | Result | Evidence |
|---|---|---|
| 1. Concrete severity, scope/budget, batch and stop/reopen rules | PASS | [Policy diff](policy.diff): process.md Audits |
| 2. Fix impact, same-PR docs/migration and regression record required | PASS | [Policy diff](policy.diff): Fix completion, G1b/G4 and implementer/QA instructions |
| 3. Role and workflow consistency | PASS | [Policy diff](policy.diff): all four roles and workflow selection/severity delegate to process.md; [inspection](validation.json) |
| 4. Documentation validated; template/release unchanged | PASS | [Validation](validation.json), [commit refs](refs.log), [provenance](provenance.json), artifact inspection |

## Fix completion record

- Contract/impact: this changes maintainer selection, review, filing and stopping behavior. Searches covered process.md, issue-workflow.md and all four agent roles for audit, severity, selection, backlog and closure rules. No application caller or provider changes.
- Documentation: updated all six affected policy documents in the same maintainer commit. Removed stale duplicated CI/SDK claims from the implementer role and delegated current check scope to main CLAUDE.md. Changed priority meanings in issue-workflow.md to a link to the canonical table. Existing unrelated historical workflow notes were not audited or rewritten.
- Compatibility: default broad-audit budget is 90 minutes total, at most three read-only lanes and two passes; the second pass only rechecks P0/P1 fixes. Fix implementation and required gate execution are separate. Freeze issue IDs; introduced regressions and confirmed P0/P1 can extend that batch with reasons; unrelated P2/P3 is backlog. Tags/releases do not reopen an audit. The canonical priority ordering is unchanged. No adopter migration, application changelog or release is needed.
- Regression verification: reviewed the complete six-file diff for conflicting rules. Checked new/changed relative links and anchors, whitespace, unchanged priority ordering, policy scope and clean unchanged main/tag. This documentation change has no executable behavior reproducer and no artificial test was added. No Flutter suite was rerun: no main code/docs or executable checks changed. Maintainer-only Markdown follows the explicit documentation lane.
- Review/evidence: self-QA inspected the diff, record and validation artifacts; independent surface review is exempt for Markdown-only changes. Required impact/docs records are enforced by maintainer instructions and review gates; this does not add an automated CI checker. Zero PNGs, no standing goldens copied/cited, no device/backend/security execution claimed.

All agreed criteria are verified. The current batch ends after evidence publication and issue closure; no new audit is triggered by this policy update.
