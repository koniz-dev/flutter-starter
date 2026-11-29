Source: [merged README](https://github.com/koniz-dev/flutter-starter/blob/9ed8d0e0f7ac5a4f29aee61831c4f2547b330068/README.md#quality-gates).

````markdown
## Quality gates

Every pull request reports the Quality gate. For code-affecting changes it runs:

- format, and `flutter analyze` with `very_good_analysis`;
- the full test suite in random order, with a 94% total line coverage floor;
- a check that `flutter pub get` and code generation leave the tree unchanged.

For docs-only changes (`**/*.md` and `docs/**`, except Dart files), the job
runs the tests that read markdown and skips format, analysis, the full suite
and its coverage floor. The job summary states which scope ran; a green
docs-only check therefore proves that narrower scope.

Pull requests that touch them also run the docs check (the docs' code samples,
paths, symbols and commands must match the code), action pinning and workflow
lint, the Android toolchain-floor check and debug build on JDK 25, and the git hook and release script
tests. Acceptance goldens are opt-in and skipped by the default host suite.
Patrol on an Android emulator, per-layer coverage and the store builds run
manually or weekly, separately from the per-PR host suite.

Run the local audit for the environment asset guard, generated-code check,
format, analysis and host tests:

```bash
./scripts/dev/audit_template.sh
```

CI also randomizes test order, enforces the total coverage floor and checks
that tracked files stay unchanged. The default local audit omits those three
checks. See [Testing](docs/guides/testing/testing-summary.md) and
[the PR check table](CLAUDE.md#which-checks-a-pr-gets) for the full scope.

````
