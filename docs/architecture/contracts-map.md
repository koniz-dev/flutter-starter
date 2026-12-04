# Contracts and adapter map

This document is the **single map** from **contracts** to **default adapters**, **providers to override**, and **optional modules**.

Every symbol and line number below was checked against `lib/` at `0e397bf`. Line
numbers drift; the symbol names are the durable part, and
`grep -rn "<symbol>" lib` is the check.

## Barrel import

For feature and core code that only need types:

- `lib/core/contracts/contracts.dart` exports all boundary contracts.

## Contract files

| Contract | File |
| --- | --- |
| HTTP transport | `lib/core/contracts/network_contracts.dart` (`INetworkClient`, `IHttpResponseCache`, `NetworkRequest`, `NetworkResponse`, `RequestCancellation`) |
| Storage | `lib/core/contracts/storage_contracts.dart` (`IKeyValueStore`, `ITokenStore`) |
| Design tokens | `lib/core/contracts/design_tokens_contracts.dart` (`AppDesignTokens`) |
| Presentation controllers | `lib/core/contracts/state_boundary_contracts.dart` (`ISessionTerminationSink`) |

## Swap map (default wiring)

**Read the Status column before you plan a swap.** Every row below is
load-bearing: production code consumes each contract, so following its "To
replace" column changes what the app does. That was not always so, and
[adr/0006-contract-status-and-slice-shape.md](adr/0006-contract-status-and-slice-shape.md)
records how the rows that were not got there: `AppDesignTokens` was wired -
`AppTheme` is typed on the abstraction and builds a theme from any
implementation of it - and the contracts below were removed.

Three rows that used to sit here were answered by deletion rather than by wiring.
`AppNavigator` went - the contract, its adapter
and its provider are gone, and navigation is the `Navigation` row below.
`IAuthController` went, with `AuthStateSnapshot`, `ControllerStateSnapshot`
and `authControllerProvider`: the notifier implemented it, but the provider
had no reader - the UI reads the generated `authProvider` directly - so the
same ADR removed it rather than route every auth screen through a second,
hand-written provider.
`ITasksController` went too, together with `TasksStateSnapshot`, from `state_boundary_contracts.dart`: it had no implementor
and no consumer, and it had drifted from the tasks slice's notifier in both directions - it
declared `loadTasks()` and `clearError()` the notifier never had, and lacked the
`updateTask` the notifier does have. None of the three has a row below, which is the
point: a contract that only this file mentions is the defect, not the
documentation of one.

| Status | Means |
| --- | --- |
| **Live** | Production code in `lib/` is typed on the contract and runs against it. Swapping the implementation changes behavior. |
| **No production consumer** | An implementation exists, and for some rows a provider binds it to the contract, but nothing in `lib/` reads that binding. Tests may. Swapping the implementation changes nothing until a consumer exists. |
| **No implementor** | The contract is declared and nothing anywhere implements it. **No contract is in this state today** - `ITasksController` was the last one and was deleted. The row stays so the state has a name if it recurs. |

| Contract / surface | Status | Default implementation | Wired in / consumed by | To replace |
| --- | --- | --- | --- | --- |
| `INetworkClient` | **Live** | `DioNetworkClient` (`lib/core/network/adapters/dio_network_client.dart`) | Field typed on the contract in `ApiClient` (`lib/core/network/api_client.dart`); every verb routes through `_send` to `_networkClient.send`. The default binds `DioNetworkClient`. | Pass your configured client and its cache to `ApiClient.withTransport`, then override `apiClientProvider`; existing feature datasources keep working. See the [replacement recipe](../api/examples/api-integration.md#replace-the-http-transport) for required policies. |
| `ApiClient` (concrete class, not a contract) | **Live** | Dio + interceptors | `apiClientProvider` (`lib/core/di/providers.dart`); `networkClientProvider` is a typed alias of the same instance, read at `lib/features/auth/di/auth_providers.dart` | Override `apiClientProvider` with `ApiClient.withTransport`; the default constructor retains its Dio policy stack. |
| `IHttpResponseCache` | **Live** | `CacheInterceptor` (`lib/core/network/interceptors/cache_interceptor.dart`) | Exposed as `ApiClient.responseCache` (`lib/core/network/api_client.dart`); held by `AuthInterceptor` (`lib/core/network/interceptors/auth_interceptor.dart`) and by `AuthRepositoryImpl` (`lib/features/auth/data/repositories/auth_repository_impl.dart`), wired at `lib/features/auth/di/auth_providers.dart` | Supply the actual transport cache as `responseCache` to `ApiClient.withTransport`. Auth logout resolves this same port; the custom transport must also use it on forced logout. |
| `IKeyValueStore` | **Live** | `StorageService` (`lib/core/storage/storage_service.dart`) | `keyValueStoreProvider` (`lib/core/di/providers.dart`), read at `lib/features/auth/di/auth_providers.dart` and by each feature's DI; fields typed on the contract at `lib/features/auth/data/datasources/auth_local_datasource.dart` and each feature's local data source; startup locale restoration also uses this port | Override `keyValueStoreProvider`; for complete startup replacement also follow the [storage wiring recipe](../api/core/storage.md#replace-storage-including-startup-migrations) |
| Startup storage migrations | **Live** | `StorageMigrationService` over the native stores | `storageInitializationProvider` awaits `storageMigrationServiceProvider` before session and locale restoration | Override `storageMigrationServiceProvider` with `StorageMigrationService.withStores`, both `IStorageService` instances and explicit initializers. Preserve `IStrictStringRead` for adapters hiding read failures; see the [complete wiring recipe](../api/core/storage.md#replace-storage-including-startup-migrations). |
| `ITokenStore` | **Live** | `SecureTokenStore` (`lib/core/storage/adapters/secure_token_store.dart`) | `tokenStoreProvider` (`lib/core/di/providers.dart`), read at `lib/features/auth/di/auth_providers.dart` and `lib/core/di/providers.dart`; fields typed on the contract at `lib/core/network/interceptors/auth_interceptor.dart` and `lib/features/auth/data/datasources/auth_local_datasource.dart` | Provider override |
| `ISessionTerminationSink` | **Live** | `RiverpodSessionTerminationSink` (`lib/features/auth/presentation/providers/auth_provider.dart`) | Bound to `sessionTerminationSinkProvider` by `authModuleOverrides` (`lib/features/auth/di/auth_providers.dart`) and read into `AuthInterceptor` at `lib/core/di/providers.dart`; held at `lib/core/network/interceptors/auth_interceptor.dart` and invoked on forced logout | Implement the contract and pass it in the same place |
| `SignOut` / `signOutProvider` | **Live** | Default callback throws `StateError`; the auth module binds it to `AuthNotifier.logout` | Bound by `authModuleOverrides` (`lib/features/auth/di/auth_providers.dart`); consumed by the home app-bar sign-out action (`lib/features/home/presentation/screens/home_screen.dart`) | Override `signOutProvider` at the composition root, or remove the action in an anonymous app |
| Navigation (extension, not a contract) | **Live** | `NavigationExtensions` on `BuildContext` (`lib/core/routing/navigation_extensions.dart`) over `go_router` | Every screen that navigates, e.g. `lib/features/auth/presentation/screens/login_screen.dart` and `register_screen.dart`. The router itself is `goRouterProvider` (`lib/core/routing/app_router.dart`). | Rewrite `navigation_extensions.dart` and the `lib/features/*/routing/*_routes.dart` modules against your router. There is no navigation contract to implement - see [adr/0003-navigation-boundary.md](adr/0003-navigation-boundary.md) |
| `AppDesignTokens` | **Live** | `DefaultDesignTokens` (`lib/shared/design_system/tokens/default_design_tokens.dart`) | `AppTheme` (`lib/shared/theme/app_theme.dart`): its token field is typed on the contract, and `AppTheme.light(tokens)` / `AppTheme.dark(tokens)` build a theme from any implementation. `lightTheme` and `darkTheme`, which `lib/main.dart` passes to the app, are those builders applied to the default tokens. | Implement `AppDesignTokens` and pass it to `AppTheme.light` / `AppTheme.dark` in `lib/main.dart`, or bind it as `AppTheme`'s default. The dark surfaces and the on-dark primary and error colours are fixed in `AppTheme.dark`, not tokens. |

There used to be an `ITasksController` row naming a
controller provider that has never existed anywhere in the tree - the name is
deliberately not repeated here, so that grepping for it stays a clean test.
The contract itself was deleted after that.

That is no longer left to a reviewer. Every identifier named in the tables
above and below - providers, types, and the members the rows point at -
carries a `<!-- symbol: <path> <name> -->` directive (members as
`Type.member`),
checked by `tool/doc_symbols.dart` from both `dart run tool/check_docs.dart`
(Docs check, which fires when this file changes) and `test/docs/doc_symbols_test.dart`
(Quality gate, which fires when `lib/` changes). The directives are HTML
comments, so they are invisible in the rendered page; they live here rather
than inline in the cells so the tables stay readable. **If you add or edit a
row, add a directive for every identifier you put in it** - a symbol whose only
occurrence in the repository is this file is the tell, and the directive is what
turns that from a convention into a gate. The tables cite files without line
numbers on purpose: line anchors rotted within weeks, most of them off by a few
lines, while a directive fails the moment the
name it guards moves or disappears.

<!-- symbol: lib/core/di/providers.dart apiClientProvider -->
<!-- symbol: lib/core/di/providers.dart networkClientProvider -->
<!-- symbol: lib/core/di/providers.dart keyValueStoreProvider -->
<!-- symbol: lib/core/di/providers.dart storageMigrationServiceProvider -->
<!-- symbol: lib/core/di/providers.dart storageInitializationProvider -->
<!-- symbol: lib/core/storage/storage_migration_service.dart StorageMigrationService.withStores -->
<!-- symbol: lib/core/storage/storage_service.dart IStorageService -->
<!-- symbol: lib/core/storage/storage_service.dart IStrictStringRead -->
<!-- symbol: lib/core/di/providers.dart tokenStoreProvider -->
<!-- symbol: lib/core/logging/logging_providers.dart loggingServiceProvider -->
<!-- symbol: lib/core/routing/app_router.g.dart goRouterProvider -->
<!-- symbol: lib/features/auth/presentation/providers/auth_provider.g.dart authProvider -->
<!-- symbol: lib/core/security/rasp_providers.dart raspServiceProvider -->
<!-- symbol: lib/core/logging/error_reporter_providers.dart errorReporterProvider -->
<!-- symbol: lib/features/feature_flags/presentation/providers/feature_flags_providers.g.dart featureFlagsRemoteDataSourceProvider -->
<!-- symbol: lib/core/network/adapters/dio_network_client.dart DioNetworkClient -->
<!-- symbol: lib/core/network/api_client.dart ApiClient._networkClient -->
<!-- symbol: lib/core/network/api_client.dart ApiClient._send -->
<!-- symbol: lib/core/network/api_client.dart ApiClient.networkClient -->
<!-- symbol: lib/core/network/api_client.dart ApiClient.withTransport -->
<!-- symbol: lib/core/contracts/network_contracts.dart RequestCancellation -->
<!-- symbol: lib/core/contracts/network_contracts.dart NetworkRequest.cancellation -->
<!-- symbol: lib/core/network/api_client.dart ApiClient.responseCache -->
<!-- symbol: lib/core/network/interceptors/cache_interceptor.dart CacheInterceptor -->
<!-- symbol: lib/core/network/interceptors/auth_interceptor.dart AuthInterceptor._responseCache -->
<!-- symbol: lib/core/network/interceptors/auth_interceptor.dart AuthInterceptor._tokenStore -->
<!-- symbol: lib/core/network/interceptors/auth_interceptor.dart AuthInterceptor._sessionSink -->
<!-- symbol: lib/features/auth/data/repositories/auth_repository_impl.dart AuthRepositoryImpl -->
<!-- symbol: lib/core/storage/storage_service.dart StorageService -->
<!-- symbol: lib/core/storage/adapters/secure_token_store.dart SecureTokenStore -->
<!-- symbol: lib/features/auth/presentation/providers/auth_provider.dart RiverpodSessionTerminationSink -->
<!-- symbol: lib/features/auth/presentation/providers/auth_provider.dart AuthNotifier -->
<!-- symbol: lib/features/auth/di/auth_providers.dart authModuleOverrides -->
<!-- symbol: lib/core/di/providers.dart sessionTerminationSinkProvider -->
<!-- symbol: lib/core/di/providers.dart SignOut -->
<!-- symbol: lib/core/di/providers.dart signOutProvider -->
<!-- symbol: lib/features/auth/presentation/providers/auth_provider.dart AuthNotifier.logout -->
<!-- symbol: lib/core/routing/navigation_extensions.dart NavigationExtensions -->
<!-- symbol: lib/shared/design_system/tokens/default_design_tokens.dart DefaultDesignTokens -->
<!-- symbol: lib/shared/theme/app_theme.dart AppTheme._tokens -->
<!-- symbol: lib/features/feature_flags/data/datasources/feature_flags_remote_datasource.dart NoOpFeatureFlagsRemoteDataSource -->
<!-- symbol: lib/features/feature_flags/data/datasources/feature_flags_remote_datasource.dart FeatureFlagsRemoteDataSource -->

Those `.g.dart` paths are intentional. `goRouterProvider` and
`authProvider` are generated from
Riverpod annotations and exist nowhere else, so a checker that skipped
generated output would skip exactly the identifiers an adopter is most likely
to mistype.

## Adapter directories (convention)

| Kind | Directory |
| --- | --- |
| Network | `lib/core/network/adapters/` |
| Storage | `lib/core/storage/adapters/` |
| Routing | None. Navigation is a `BuildContext` extension, not a contract plus adapter; `go_router` stays inside `lib/core/routing/` |
| Theme | Prefer tokens in `lib/shared/design_system/` + `lib/shared/theme/app_theme.dart` |
| State | Notifiers under `lib/features/*/presentation/providers/`, read directly through their generated providers; none sits behind a controller contract |

## Optional modules

| Module | Default | Concrete / notes | Override or template |
| --- | --- | --- | --- |
| Remote feature flags | `NoOpFeatureFlagsRemoteDataSource` (`lib/features/feature_flags/data/datasources/feature_flags_remote_datasource.dart`) | **No Firebase implementation ships in this repository.** Write your own `FeatureFlagsRemoteDataSource` (the contract is in the same file) | Override `featureFlagsRemoteDataSourceProvider`, generated from the `@Riverpod(keepAlive: true) featureFlagsRemoteDataSource` function at `lib/features/feature_flags/presentation/providers/feature_flags_providers.dart` <!-- strip:feature-flags line --> |
| RASP | `NoOpRaspService` | `freerasp` (opt-in template; not a default dependency) | `raspServiceProvider` in `lib/core/security/rasp_providers.dart` |
| Firebase Performance | No-op via performance providers | Firebase SDK | `lib/core/performance/performance_providers.dart` (see comments there) |
| Crash / error reporting | `NoOpErrorReporter` (`lib/core/logging/noop_error_reporter.dart`) | Your `IErrorReporter` (`lib/core/logging/i_error_reporter.dart`); a Crashlytics example is `lib/core/logging/crashlytics_error_reporter_template.dart`. `LoggingService.error` forwards to it | Override `errorReporterProvider` in `lib/core/logging/error_reporter_providers.dart` |
| GraphQL | Template | `lib/core/network/graphql_client_template.dart` | Copy/adapt; keep REST behind `INetworkClient` |
| Isar / local DB | Template + interface | `lib/core/storage/isar_database_template.dart`, `local_database.dart` | Opt-in persistence |
| Patrol E2E | Dev dependency | `integration_test/` | Optional flows |

<!-- strip:strip-tool start -->
**Stripped starter:** `dart run tool/strip_sample_features.dart --apply` removes the sample `tasks` and `feature_flags` modules. Rows above that reference those paths describe the **full** tree only; after strip, use `tool/golden/stripped/` as the rewired baseline.
<!-- strip:strip-tool end -->

## Dependency direction

- Features depend on **contracts** and **domain**, not on vendor SDKs in domain.
- Adapters depend on **contracts + vendor**.
- Composition root (`lib/core/di/providers.dart`, `main.dart`, feature DI files) **binds** implementations.
- `lib/core/**` and `lib/shared/**` do not import `lib/features/**`. The route registry seam (`routes_registry.dart`) is exempt by design, and it is also where the auth redirect gets its input: core declares `SessionStatus`, and the registry's `sessionStatusProvider` takes it from the auth slice, so `app_router.dart` names no feature. Where core needs something a feature owns - refreshing a token on a 401 - it declares the port and the feature supplies the adapter through `authModuleOverrides`, applied in `createAppContainer()`. `test/tooling/import_rules_test.dart` enforces the direction, and also keeps a feature's `domain/` free of its own `data/` and `presentation/`, of other features, of `package:dio`, and of every Flutter UI library (only `package:flutter/foundation.dart` is allowed).

## Related

- [Super starter hub](super-starter-hub.md)
- [Choose your stack](choose-your-stack.md)
