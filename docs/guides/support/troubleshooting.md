# Troubleshooting

This guide covers common issues, solutions, and frequently asked questions.

## Quick diagnosis (30 seconds)

Run these commands first; they answer 80% of “why doesn’t it build/run/test?”:

```bash
flutter --version
flutter doctor -v
flutter pub get
dart analyze
flutter test --fail-fast
```

If you are stuck after that, check the sections below by symptom (build/codegen/config/routing/iOS/CI hooks).

## Common Issues

### 1. `dart format .` fails or errors under `build/`

**Problem:** On some machines, `dart format .` walks the `build/` tree and can error (e.g. broken plugin paths on Windows).

**Solutions:**
```bash
flutter clean   # optional but clears a bad build/ tree
./scripts/dev/format_dart.sh
# or explicitly:
dart format lib test integration_test tool examples
```

CI and git hooks use the scoped paths above, not the whole repo root.

### 2. Code Generation / `build_runner` errors

**Problem**: `build_runner` fails or generates incorrect code.

**Solutions:**
```bash
# Clean and regenerate
flutter clean
flutter pub get
flutter pub run build_runner clean
flutter pub run build_runner build --delete-conflicting-outputs
```

**If issues persist:**
- Check for syntax errors in `@freezed` or `@JsonSerializable` classes
- Ensure all required imports are present
- Delete generated files (`.freezed.dart`, `.g.dart`) and regenerate
- If you use Riverpod codegen, ensure `build.yaml`/annotations are consistent across packages (and you didn’t rename imports without regenerating)

**Common failure messages and fixes:**
- **`Conflicting outputs`**: always run with `--delete-conflicting-outputs` (or clean + re-run).
- **`Target of URI doesn't exist`**: file moved/renamed but generated code still imports old path → clean + build again.
- **Analyzer sees stale generated files**: restart IDE analysis server after regen.

### 3. Configuration Not Loading

**Problem**: Environment variables not being read.

**Solutions:**
1. Ensure `.env` file exists in project root
2. Pass it to the build: `flutter run --dart-define-from-file=.env`. `.env` is deliberately **not** in the `assets:` list - an asset ships in every release artifact - so it is not read without that flag. See [Never ship a secret in the bundle](../configuration.md#never-ship-a-secret-in-the-bundle)
3. Check the key exists in `DartDefines.values` (`lib/core/config/dart_defines.dart`): a key missing there resolves to empty on every platform, Flutter web included. See [What works where](../configuration.md#what-works-where)
4. Do a full restart (not hot reload) after changing `.env`; dart-defines need a rebuild

**Debug:**
```dart
if (AppConfig.isDebugMode) {
  AppConfig.printConfig(); // Prints all config values
}
```

### 4. Provider Not Found Errors

**Problem**: `Bad state: No ProviderScope found` (a `StateError` from Riverpod)
when a widget reads a provider. (`ProviderNotFoundException` is
`package:provider`'s error, not Riverpod's.)

**Solutions:**
1. Ensure widget is wrapped in `ProviderScope` or `UncontrolledProviderScope`
2. Check the provider is declared where its layer puts it: a feature's in
   `lib/features/<feature>/di/<feature>_providers.dart`, a core service's in
   `lib/core/di/`
3. Verify provider name is correct (case-sensitive)
4. Ensure provider is registered before use

**Extra tip (tests):**
- Prefer `ProviderContainer(overrides: [...])` + `container.read(...)` for unit tests.
- For routing tests, validate current location via `GoRouter.routeInformationProvider.value.uri.path` to avoid brittle widget-finder assertions.

### 5. Network/API Errors

**Problem**: API calls failing or timing out.

**Solutions:**
1. Check `BASE_URL` in configuration
2. Verify network connectivity
3. Check API timeout settings in `AppConfig`
4. Review interceptor logs (if HTTP logging enabled)
5. Verify authentication tokens are valid

### 6. Storage Errors

**Problem**: Storage operations failing.

**Solutions:**
1. Ensure `storageInitializationProvider` is awaited in `main()`
2. Check platform permissions (Android/iOS)
3. Verify storage keys are correct
4. For secure storage, check platform-specific setup

### 7. Test Failures

**Problem**: Tests failing after changes.

**Solutions:**
```bash
# Run tests with verbose output
flutter test --verbose

# Run specific test file
flutter test test/path/to/test.dart

# Clean and re-run
flutter clean
flutter pub get
flutter test
```

**Common causes:**
- Missing mocks
- Provider not initialized in tests
- Async operations not awaited
- State not reset between tests

**If tests try to hit real network:**
- Widget tests must not depend on external URLs. Use `HttpOverrides` or mock the network image loading to make tests deterministic.

**If `git push` fails with “failed to push some refs” but the real reason is tests:**
- The pre-push hook runs `flutter test` on the current working tree for branch updates, not on the pushed commit tips. Uncommitted edits can therefore affect the result. A push containing only tags or branch deletions skips the suite; a mixed push that updates a branch still runs it. Scroll up: the first failing test is the root cause.

**If commits are slow in a large repository:**
- The pre-commit hook exports the entire tracked repository to a temporary tree before checking staged app source. In a monorepo this includes unrelated tracked assets: runtime and temporary disk usage scale with the whole tracked tree, not just the changed app files.

### 8. Import Errors

**Problem**: Cannot find imports or "file not found" errors.

**Solutions:**
1. Run `flutter pub get`
2. Run code generation: `flutter pub run build_runner build`
3. Restart IDE/analysis server
4. Check file paths are correct
5. Verify `analysis_options.yaml` settings

### 9. Hot Reload Not Working

**Problem**: Changes not reflected after hot reload.

**Solutions:**
1. Some changes require hot restart (`R` in the terminal):
   - Provider changes
   - Static variable changes
2. Configuration (`.env`, `--dart-define`) is compiled in as constants, so
   neither hot reload nor hot restart picks it up: stop the app and run
   `flutter run` again.

### 10. GoRouter redirects / “stuck on login” / unexpected navigation

**Problem**: Navigation keeps redirecting (e.g. always to `/login`) or routes don’t match expected paths.

**Quick checks:**
1. Confirm route constants and registered routes match (see `lib/core/routing/app_routes.dart` and `lib/core/routing/routes_registry.dart`).
2. Check the session state the router redirect reads: `sessionStatusProvider` in `lib/core/routing/routes_registry.dart`, bound to `AuthSessionStatusNotifier` (`lib/features/auth/routing/auth_routes.dart`), which follows `authNotifierProvider` and `sessionRestorationProvider`. While it reads `restoring`, the redirect holds the requested location.
3. In tests, use `MaterialApp.router(routerConfig: router)` and assert `router.routeInformationProvider.value.uri.path`.

### 11. iOS CocoaPods issues

**Problem**: iOS build fails with Pod / Xcode errors.

**Solutions:**
```bash
flutter clean
flutter pub get
cd ios
pod repo update
pod install
cd ..
```

If you changed iOS bundle id or signing, open `ios/Runner.xcworkspace` and verify Signing & Capabilities.

<!-- strip:bricks start -->
### 12. Mason issues (bricks, versions, missing commands)

**Problem**: `mason`/`mason get`/`mason make ...` fails.

**Solutions:**
```bash
dart pub global activate mason_cli 0.1.4
mason --version
mason get
```

**Common causes:**
- Mason CLI not installed globally.
- Brick constraints not met (check `environment.mason` in `bricks/**/brick.yaml`).
- You renamed the repo/package and expected Mason to rewrite Markdown automatically (it doesn’t; docs may still show `flutter_starter` until you update them).
<!-- strip:bricks end -->

## FAQ

**Q: How do I add a new dependency?**
A: Add it to `pubspec.yaml`, run `flutter pub get`, and update documentation if it's a major addition.

**Q: How do I debug provider state?**
A: Use Riverpod DevTools or add debug prints in provider build methods. Check `ref.watch` vs `ref.read` usage.

**Q: When should I use `ref.read` vs `ref.watch`?**
A: Use `ref.read` for one-time access (callbacks). Use `ref.watch` for reactive access (in build methods).

**Q: How do I test providers?**
A: Use `ProviderScope` in tests and provide mock dependencies. See test examples in `test/` directory.

**Q: How do I handle errors in UI?**
A: Use `Result.when()` to handle success/failure. Show user-friendly messages based on failure type.

**Q: Can I use other state management solutions?**
A: This project uses Riverpod. If you need alternatives, discuss with the team first as it affects architecture.

**Q: How do I add environment-specific code?**
A: Use `AppConfig.isDevelopment`, `AppConfig.isStaging`, or `AppConfig.isProduction` to conditionally execute code.

**Q: How do I add new configuration variables?**
A: Add the key to `.env.example` *and* to `DartDefines.values` in `lib/core/config/dart_defines.dart` - a key reaches a build only through that table, and `test/core/config/dart_defines_test.dart` fails if the two drift apart. Then add a typed getter in `AppConfig`. `EnvConfig` needs no change. See [Why the dart-define keys are declared in a table](../configuration.md#why-the-dart-define-keys-are-declared-in-a-table).

## Where to Get Help

1. **Documentation**:
   - [API Documentation](../../api/README.md)
   - [Common Patterns](../../api/examples/common-patterns.md)
   - [Architecture Docs](../../architecture/README.md)

2. **Code Examples**:
   - Check existing features (e.g., `lib/features/auth/`)
   - Review test files for usage patterns
   - See [Examples](../../api/examples/)

3. **Team Resources**:
   - Ask in team chat/Slack
   - Create an issue in the repository
   - Request code review early for guidance

4. **External Resources**:
   - [Flutter Documentation](https://docs.flutter.dev/)
   - [Riverpod Documentation](https://riverpod.dev/)
   - [Dart Documentation](https://dart.dev/)

## Next Steps

- Review [Getting Started](../onboarding/getting-started.md) if setup issues persist
- Check [Common Tasks](../features/common-tasks.md) for development patterns
- Review [Customization Guide](../migration/customization-guide.md) for adaptation workflow


