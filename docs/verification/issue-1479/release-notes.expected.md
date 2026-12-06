### Updated

- Update `go_router` from 18.1.4 to 18.1.5 and `material_ui` from 1.11.1 to 1.12.0. Public application APIs and adopter app version are unchanged. The tested SDK remains Flutter 3.50.1 / Dart 3.14.0; declared and locked Dart 3.13 / Flutter 3.47 floors remain unchanged.
- Retain `very_good_analysis` 11.0.0. Version 11.1.0 requires Dart 3.14 and is deferred; the constraint is bounded to `>=11.0.0 <11.1.0`, with matching Dependabot ignore rules for 11.1+. Review the range and ignore entry together when intentionally migrating the SDK floor. No lint rule is disabled.
- `material_ui` 1.12.0 changes default Material 3 dialog/modal-sheet/drawer scrim fallback opacity from 54% to 32% using `ColorScheme.scrim`, and gives drawers dialog semantics. Review adopter visual/semantics baselines that assert those defaults.

See the [patch migration guide](https://github.com/koniz-dev/flutter-starter/blob/v6.0.1/docs/guides/migration/upgrading-this-starter.md#v600-to-v601).
