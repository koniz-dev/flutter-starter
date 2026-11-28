# ADR 0006: Which core contracts are load-bearing, and which feature slice shape is canonical

- Status: Accepted
- Date: 2026-09-26
- Supersedes: [0005-state-boundary.md](0005-state-boundary.md)

## Context

`lib/core/contracts/` has declared boundary contracts since ADRs 0001-0005 were
written, and nothing in this repository ever recorded which of them the running
app actually depends on. A review once claimed that "the contracts layer is
largely dead"; that was true on 2026-09-14 and is not true now. Two contracts
that did not exist at the time -
`IHttpResponseCache` and
`ISessionTerminationSink` - were added
specifically to hold the dependency rule, and two dead ones have since been
deleted.

The gap this ADR closes is not "some contracts are dead". It is that **no
document assigned a verdict**, so a contract with no consumer looked identical
to one that had simply not been wired yet, and three of them sat that way for
months. [contracts-map.md](../contracts-map.md) describes what the wiring *is*;
this ADR records what each contract's status *should be*, which is a different
question and the one nobody was answering.

Every line and symbol below was re-derived against `main` at `da030fa` with
`grep -rn "<symbol>" lib`.

## Decision 1: a verdict for every boundary contract

**"Declared with no production consumer" is not a status a contract may hold.**
Every contract in `lib/core/contracts/` is either load-bearing - production code
in `lib/` is typed on it and runs against it - or it is removed. A contract in
neither state is a claim the template makes and does not keep, and it is
exactly what turned up when `ITasksController` had
drifted from `TasksNotifier` in both directions with nobody noticing.

Nine boundary contracts have existed across that review. Here is each one.

### Load-bearing (5)

| Contract | Named production consumer | Implementation |
|---|---|---|
| `INetworkClient` | `ApiClient._networkClient` (`lib/core/network/api_client.dart`), called from `ApiClient._send`, which every verb method routes through | `DioNetworkClient` (`lib/core/network/adapters/dio_network_client.dart`) |
| `IKeyValueStore` | `AuthLocalDataSourceImpl` (`lib/features/auth/data/datasources/auth_local_datasource.dart`) and every sample slice's local data source, `AuthInterceptor` (`lib/core/network/interceptors/auth_interceptor.dart`) | `StorageService` (`lib/core/storage/storage_service.dart`) |
| `ITokenStore` | `AuthInterceptor`, `CacheInterceptor` (`lib/core/network/interceptors/cache_interceptor.dart`), `AuthLocalDataSourceImpl` | `SecureTokenStore` (`lib/core/storage/adapters/secure_token_store.dart`) |
| `IHttpResponseCache` | `AuthInterceptor._responseCache`, `AuthRepositoryImpl.httpCache` (`lib/features/auth/data/repositories/auth_repository_impl.dart`), exposed as `ApiClient.responseCache` | `CacheInterceptor` |
| `ISessionTerminationSink` | `AuthInterceptor._sessionSink`, declared as a port in `lib/core/di/providers.dart` and filled by `authModuleOverrides` | `RiverpodSessionTerminationSink` (`lib/features/auth/presentation/providers/auth_provider.dart`) |

<!-- symbol: lib/core/network/api_client.dart ApiClient._networkClient -->
<!-- symbol: lib/core/network/api_client.dart ApiClient._send -->
<!-- symbol: lib/core/network/api_client.dart ApiClient.responseCache -->
<!-- symbol: lib/core/network/api_client.dart ApiClient.dio -->
<!-- symbol: lib/core/network/adapters/dio_network_client.dart DioNetworkClient -->
<!-- symbol: lib/features/auth/data/datasources/auth_local_datasource.dart AuthLocalDataSourceImpl -->
<!-- symbol: lib/core/network/interceptors/auth_interceptor.dart AuthInterceptor -->
<!-- symbol: lib/core/network/interceptors/auth_interceptor.dart AuthInterceptor._responseCache -->
<!-- symbol: lib/core/network/interceptors/auth_interceptor.dart AuthInterceptor._sessionSink -->
<!-- symbol: lib/core/storage/storage_service.dart StorageService -->
<!-- symbol: lib/core/network/interceptors/cache_interceptor.dart CacheInterceptor -->
<!-- symbol: lib/core/storage/adapters/secure_token_store.dart SecureTokenStore -->
<!-- symbol: lib/features/auth/data/repositories/auth_repository_impl.dart AuthRepositoryImpl.httpCache -->
<!-- symbol: lib/features/auth/presentation/providers/auth_provider.dart RiverpodSessionTerminationSink -->
<!-- symbol: lib/core/contracts/design_tokens_contracts.dart AppDesignTokens -->
<!-- symbol: lib/shared/design_system/tokens/default_design_tokens.dart DefaultDesignTokens -->
<!-- symbol: lib/shared/theme/app_theme.dart AppTheme._tokens -->

`IKeyValueStore` and `ITokenStore` are listed separately here even though
contracts-map.md pairs them: they have different implementations and different
consumer sets, and a verdict is per contract.

### Removed (2)

| Contract | Why |
|---|---|
| `AppNavigator` | `appNavigatorProvider` was read only by its own test. `NavigationExtensions` is the single navigation API; see [0003-navigation-boundary.md](0003-navigation-boundary.md). The contract, its `GoRouterNavigatorAdapter` and the provider are all gone - `grep -rn "AppNavigator" lib` returns nothing |
| `ITasksController` | No implementor and no consumer, and it had drifted from `TasksNotifier` in both directions - it declared `loadTasks()` and `clearError()` the notifier never had, and lacked the `updateTask` it does have. Deleted with `TasksStateSnapshot` rather than manufacturing an implementor |

### Verdict: remove (1)

**`IAuthController` is removed**, with `AuthStateSnapshot`,
`ControllerStateSnapshot`, `authControllerProvider` and the
`implements IAuthController` clause on `AuthNotifier`
(`lib/features/auth/presentation/providers/auth_provider.dart`). This verdict
has been carried out: `grep -rn "IAuthController" lib test` returns nothing.

`AuthNotifier` did implement it, so this was not the `ITasksController` case
exactly - but `authControllerProvider` had **zero readers** in `lib/` and
`test/`; the UI reads the generated `authProvider` directly. The "UI depends on
controller contracts" direction ADR 0005 proposed has not been carried out in
the six months since 0005 was written, and its tasks half was reversed rather
than completed. One contract with an implementor, no consumer and no schedule is the
same claim-not-kept as one with neither.

The alternative - wire the UI onto `authControllerProvider` - was rejected.
It would mean routing every auth screen through a hand-written `Provider` that
re-exposes the generated notifier, losing `@riverpod` code generation at the
call site to gain an abstraction with one implementor and no second candidate.
The starter would be teaching indirection for its own sake, which is the
failure mode ADR 0003 identified for `AppNavigator` and resolved the same way.

The change belonged with the auth slice, following the precedent of the change
that removed `ITasksController` from
`lib/core/contracts/state_boundary_contracts.dart` together with the tasks
slice rather than splitting a four-line deletion in two.

### Verdict: wire it (1)

**`AppDesignTokens` is load-bearing**, by typing `AppTheme`'s token
field on the abstraction instead of the concrete class. This verdict has been
carried out:

```dart
// lib/shared/theme/app_theme.dart, AppTheme
static const _tokens = DefaultDesignTokens();        // before
static const AppDesignTokens _tokens = DefaultDesignTokens();   // now
```

Before it, nothing in `lib/` was typed on `AppDesignTokens`: `grep -rn
"AppDesignTokens" lib` returned the declaration
(`lib/core/contracts/design_tokens_contracts.dart`) and
`DefaultDesignTokens implements AppDesignTokens`
(`lib/shared/design_system/tokens/default_design_tokens.dart`), and nothing
else. So the swap [0004-theme-token-boundary.md](0004-theme-token-boundary.md)
promises required editing `app_theme.dart`, not overriding anything. `AppTheme`
now also exposes `light(tokens)` and `dark(tokens)`, which build a theme from
any implementation of the contract.

This one is wired rather than removed because the cost is a type annotation and
the contract is the stated decision of ADR 0004, which is Accepted and not
contradicted by anything. Removing it would mean reversing ADR 0004 to save a
7-line file. The removal verdict applied to `IAuthController` does not transfer:
there the wiring cost was a rewrite of every auth screen's provider access.

The change belonged with the design system (`lib/shared/`).

## Decision 2: `auth` is the canonical feature slice shape

The three slices have three shapes. Measured on `main` at `da030fa`:

| Axis | auth | tasks | feature_flags |
|---|---|---|---|
| `di/` | yes (`di/auth_providers.dart`) | yes (`di/tasks_providers.dart`) | **no** |
| `domain/usecases/` | 6 | 6 | **0** |
| `data/models/` | yes | yes | **no** |
| `routing/` | yes (`auth_routes.dart`) | yes (`tasks_routes.dart`) | yes (`feature_flags_routes.dart`) |
| Wiring lives in | `di/` | `di/` | **`presentation/providers/`** |
| Directories no other slice has | `presentation/widgets/` | - | `data/services/` |

The `routing/` row corrects an earlier table, which recorded tasks as having no `routing/`. It has one; all three slices do.

**`auth` is canonical.** It is the only slice that has every axis, it is the
shape the feature generators produce,
and it is the slice an adopter reads first because it is the one with a real
network boundary. Per axis:

| Axis | Rule | tasks | feature_flags |
|---|---|---|---|
| `di/` | A slice's wiring lives in `di/<slice>_providers.dart`. | conforms: its wiring is `di/tasks_providers.dart`. `TasksSessionWipe` (`presentation/providers/tasks_provider.dart`) imports `data/datasources/tasks_local_datasource.dart` to type the data source it clears on sign-out, the one `presentation/` -> `data/` edge outside feature_flags | **should conform; not carried out.** The wiring is still `presentation/providers/feature_flags_providers.dart`, and its imports of the local and remote data sources and the repository implementation are three of the four `presentation/` -> `data/` import edges in `lib/`. Moving the file to `di/` removes them without changing a line of logic, but repoints every importer in `lib/`, `test/` and the docs, so it is a follow-up below rather than done |
| `domain/usecases/` | A slice exposes its operations as use cases, not as repository calls from a notifier. | conforms (6) | **legitimately differs.** Feature flags has no orchestration to put in a use case: every operation is a single repository read or write, and `FeatureFlagsManager` (`domain/feature_flags_manager.dart`) is the policy layer. A use case per flag read would be a pass-through |
| `data/models/` | A slice that crosses a serialization boundary has models distinct from its entities. | conforms | **legitimately differs.** `FeatureFlag` is persisted as-is through `IKeyValueStore` with no wire format to map, so a model would duplicate the entity |
| `routing/` | A slice that owns screens declares them in `routing/<slice>_routes.dart`. | conforms | conforms |
| Wiring location | Same as `di/`. | conforms | **should conform; not carried out** (see `di/`) |

`data/services/` is feature_flags-only and is **not** part of the canonical
shape; nothing in this ADR requires deleting it, but no new slice should grow
one. Feature flags also had a `presentation/examples/` screen that nothing
constructed; it was removed because it opened the flag-override screen
directly, around the debug-only route gate.

The feature generators (`scripts/dev/create_feature.sh` and its PowerShell
twin, and the `feature_clean` brick while it is kept) produce
`data/{datasources,models,repositories}`,
`di/`, `domain/{entities,repositories,usecases}`,
`presentation/{providers,screens}` and `routing/` - the auth shape. `routing/`
was missing when this ADR was written and has been added since, to the brick
and to both `create_feature` scripts.

## Decision 3: two outcomes this ADR records rather than decides

Both were decided alongside this review. They are
here because an ADR that omits them leaves a reader guessing.

**`ApiClient`'s Dio surface.** The
`Response`-returning overloads are **removed**: every verb on `ApiClient` now
returns `NetworkResponse<dynamic>` (`get`, `post`, `put` and `delete` in
`api_client.dart`) and `_sendWithCompatibility`, which rebuilt a Dio `Response` out of a
`NetworkResponse`, is gone. `Dio get dio` is **kept, undeprecated**, as
a documented escape hatch that is deliberately not on any request path - for
swapping `Dio.httpClientAdapter`, inspecting `Dio.interceptors` or reading
`BaseOptions`. Typing a data source on what it returns puts `package:dio` back
in the feature layer, which is the leak this closed;
`test/tooling/import_rules_test.dart` now guards that.

**`AppNavigator`.** Deleted, with
`GoRouterNavigatorAdapter` and `appNavigatorProvider`. `NavigationExtensions` on
`BuildContext` is the one navigation API, and `go_router` stays inside
`lib/core/routing/`. [0003-navigation-boundary.md](0003-navigation-boundary.md)
is Accepted and carries the full argument.

## Relationship to ADR 0005

This ADR **supersedes** [0005-state-boundary.md](0005-state-boundary.md).

0005 proposed controller contracts for feature orchestration and named two,
`IAuthController` and `ITasksController`. One had been deleted
 and this ADR decided to delete the other, which is now done. When
an ADR's entire decision has been reversed, amending it in place produces a
document whose Decision section argues for something the repository has chosen
not to do - which is how 0005 came to carry an "Implementation status" section
contradicting its own Decision. Superseding is the honest record: 0005 stays
readable as the reasoning that was tried, and this ADR is what holds.

What is *kept* from 0005: its Context is still accurate - Riverpod is both DI
and UI state engine here. The conclusion this ADR draws from that is different.
Reducing state-engine lock-in in a **starter** is not worth an abstraction with
one implementor and no consumer; an adopter who needs it can add the contract
against their own second implementation, which is when the abstraction starts
paying for itself. The seam that did earn its keep went the other way:
`ISessionTerminationSink` and `tokenRefresherProvider`
 exist because `lib/core/` genuinely may not
import `lib/features/`, and they have real consumers on both sides.

## Consequences

### Positive

- Every contract has a verdict, so "declared but unconsumed" becomes a
  detectable defect rather than an indefinite state.
- A reviewer has a baseline for slice shape, and the feature generators
  produce the shape the ADR names.
- contracts-map.md and this ADR agree, and say different things: one is the
  wiring as it is, the other is the status as it should be.

### Trade-offs

- Two verdicts (`IAuthController` remove, `AppDesignTokens` wire) were decisions
  without execution when this was written. That is the ADR's proper output - it
  may not touch `lib/` - but the gap has to be closed by the follow-ups below,
  or this ADR becomes the next thing that records a decision nobody acts on.
  Both have been carried out.
- Declaring `auth` canonical makes `feature_flags` non-conforming on two axes.
  The ADR names which two and why the other two differences are legitimate, so
  the non-conformance is bounded rather than an open-ended cleanup. It has not
  been closed yet: the move to `di/` is the open follow-up below.

## Follow-up work this ADR creates

Each is listed with the area it touches and the exact change, so it can be
picked up directly.

| What | Area | Change |
|---|---|---|
| ~~Remove `IAuthController`~~ | auth slice | **Done.** `IAuthController`, `AuthStateSnapshot` and `ControllerStateSnapshot` are gone from `lib/core/contracts/state_boundary_contracts.dart`, as are `authControllerProvider` and the `implements` clause on `AuthNotifier`; contracts-map.md no longer has the row |
| ~~Wire `AppDesignTokens`~~ | design system | **Done.** `AppTheme._tokens` is typed on `AppDesignTokens` (`lib/shared/theme/app_theme.dart`), with `light(tokens)` / `dark(tokens)` builders; the contracts-map.md row says "Live" |
| ~~Teach the brick `routing/`~~ | tooling | **Done.** `bricks/feature_clean/__brick__` and both `create_feature` scripts generate `routing/{{feature_name}}_routes.dart` |
| Move the feature_flags wiring to `di/` | feature_flags slice | **Open.** Move `presentation/providers/feature_flags_providers.dart` to `di/feature_flags_providers.dart` and repoint its importers; `grep -rn "features/[a-z_]*/data/" lib/features/*/presentation` then lists only the tasks edge |

## Compatibility

Removing `IAuthController` is source-breaking for an adopter who typed against
it. Nothing in this repository does, and the escape hatch is the same one
`ITasksController`'s removal left: declare the contract in your own code against
your own implementations, where it has a second candidate to abstract over.
