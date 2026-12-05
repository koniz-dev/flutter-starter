# Requires PowerShell 7+ (pwsh), not Windows PowerShell 5.1.
# Scaffolds a Clean Architecture feature slice under lib/features/, plus its
# mirrored test under test/features/.
#
# Usage: pwsh scripts/dev/create_feature.ps1 <feature_name>   # snake_case
#
# Output is byte-identical to scripts/dev/create_feature.sh (LF endings, UTF-8
# without BOM); both are generated from the same verified source.
param (
    [Parameter(Mandatory = $true)]
    [string]$FeatureName
)

$ErrorActionPreference = 'Stop'

if ($FeatureName -cnotmatch '^[a-z][a-z0-9]*(_[a-z0-9]+)*$') {
    Write-Error "Feature name must be snake_case, got '$FeatureName'"
    exit 1
}

$Root = Resolve-Path (Join-Path $PSScriptRoot '..' '..')
Set-Location $Root

$BaseDir = "lib/features/$FeatureName"
$TestDir = "test/features/$FeatureName"

if ((Test-Path $BaseDir) -or (Test-Path $TestDir)) {
    Write-Error "$BaseDir or $TestDir already exists; refusing to overwrite"
    exit 1
}

# snake_case -> PascalCase (test_feature -> TestFeature). The invariant
# culture, not the current one: under a Turkish culture `i` title-cases to a
# dotted capital I, which is not a valid Dart identifier.
$Invariant = [System.Globalization.CultureInfo]::InvariantCulture
$FeaturePascal = $Invariant.TextInfo.ToTitleCase($FeatureName.Replace('_', ' ')).Replace(' ', '')
# PascalCase -> camelCase (TestFeature -> testFeature)
$FeatureCamel = $FeaturePascal.Substring(0, 1).ToLowerInvariant() + $FeaturePascal.Substring(1)

# snake_case -> kebab-case for the URL (test_feature -> test-feature)
$FeatureParam = $FeatureName.Replace('_', '-')

Write-Host "Creating feature: $FeatureName"

# LF endings and UTF-8 without a BOM, so the output matches create_feature.sh
# byte for byte no matter what core.autocrlf did to this file on checkout.
function Write-GeneratedFile {
    param([string]$Path, [string]$Content)
    $dir = Split-Path -Parent $Path
    if ($dir) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $normalized = $Content -replace "`r`n", "`n"
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText((Join-Path (Get-Location) $Path), $normalized, $utf8NoBom)
}

Write-GeneratedFile "lib/features/$($FeatureName)/domain/entities/$($FeatureName).dart" @"
import 'package:equatable/equatable.dart';

/// Domain entity for the ${FeaturePascal} feature.
final class ${FeaturePascal}Entity extends Equatable {
  /// Creates a [${FeaturePascal}Entity] with the given [id].
  const ${FeaturePascal}Entity({required this.id});

  /// Stable identifier of this ${FeaturePascal}.
  final String id;

  @override
  List<Object?> get props => [id];
}
"@

Write-GeneratedFile "lib/features/$($FeatureName)/domain/repositories/$($FeatureName)_repository.dart" @"
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/${FeatureName}/domain/entities/${FeatureName}.dart';

/// Data-layer contract for the ${FeaturePascal} feature.
abstract interface class ${FeaturePascal}Repository {
  /// Loads the [${FeaturePascal}Entity] identified by [id].
  Future<Result<${FeaturePascal}Entity>> getById(String id);
}
"@

Write-GeneratedFile "lib/features/$($FeatureName)/domain/usecases/get_$($FeatureName)_by_id_usecase.dart" @"
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/${FeatureName}/domain/entities/${FeatureName}.dart';
import 'package:flutter_starter/features/${FeatureName}/domain/repositories/${FeatureName}_repository.dart';

/// Loads a single [${FeaturePascal}Entity] by id.
final class Get${FeaturePascal}ByIdUseCase {
  /// Creates a [Get${FeaturePascal}ByIdUseCase].
  const Get${FeaturePascal}ByIdUseCase(this._repository);

  final ${FeaturePascal}Repository _repository;

  /// Runs the use case for [id].
  Future<Result<${FeaturePascal}Entity>> call(String id) => _repository.getById(id);
}
"@

Write-GeneratedFile "lib/features/$($FeatureName)/data/datasources/$($FeatureName)_remote_datasource.dart" @"
/// Remote source of raw ${FeaturePascal} data.
///
/// Implement this against ``ApiClient`` (see lib/core/network/), then
/// override the provider declared in the feature's ``di/`` directory.
abstract interface class ${FeaturePascal}RemoteDataSource {
  /// Fetches the raw JSON for [id].
  Future<Map<String, dynamic>> fetchById(String id);
}
"@

Write-GeneratedFile "lib/features/$($FeatureName)/data/models/$($FeatureName)_model.dart" @"
import 'package:flutter_starter/features/${FeatureName}/domain/entities/${FeatureName}.dart';

/// Data-layer representation of a ${FeaturePascal}.
final class ${FeaturePascal}Model {
  /// Creates a [${FeaturePascal}Model] with the given [id].
  const ${FeaturePascal}Model({required this.id});

  /// Builds a [${FeaturePascal}Model] from decoded [json].
  factory ${FeaturePascal}Model.fromJson(Map<String, dynamic> json) {
    return ${FeaturePascal}Model(id: (json['id'] ?? '').toString());
  }

  /// Stable identifier of this ${FeaturePascal}.
  final String id;

  /// Converts this model into its domain entity.
  ${FeaturePascal}Entity toEntity() => ${FeaturePascal}Entity(id: id);
}
"@

Write-GeneratedFile "lib/features/$($FeatureName)/data/repositories/$($FeatureName)_repository_impl.dart" @"
import 'package:flutter_starter/core/errors/exception_to_failure_mapper.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/${FeatureName}/data/datasources/${FeatureName}_remote_datasource.dart';
import 'package:flutter_starter/features/${FeatureName}/data/models/${FeatureName}_model.dart';
import 'package:flutter_starter/features/${FeatureName}/domain/entities/${FeatureName}.dart';
import 'package:flutter_starter/features/${FeatureName}/domain/repositories/${FeatureName}_repository.dart';

/// Default [${FeaturePascal}Repository] implementation.
final class ${FeaturePascal}RepositoryImpl implements ${FeaturePascal}Repository {
  /// Creates a [${FeaturePascal}RepositoryImpl].
  const ${FeaturePascal}RepositoryImpl({required this.remoteDataSource});

  /// Source of raw ${FeaturePascal} data.
  final ${FeaturePascal}RemoteDataSource remoteDataSource;

  @override
  Future<Result<${FeaturePascal}Entity>> getById(String id) async {
    try {
      final json = await remoteDataSource.fetchById(id);
      return Success(${FeaturePascal}Model.fromJson(json).toEntity());
    } on Exception catch (e) {
      return ResultFailure(ExceptionToFailureMapper.map(e));
    }
  }
}
"@

Write-GeneratedFile "lib/features/$($FeatureName)/di/$($FeatureName)_providers.dart" @"
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/features/${FeatureName}/data/datasources/${FeatureName}_remote_datasource.dart';
import 'package:flutter_starter/features/${FeatureName}/data/repositories/${FeatureName}_repository_impl.dart';
import 'package:flutter_starter/features/${FeatureName}/domain/repositories/${FeatureName}_repository.dart';
import 'package:flutter_starter/features/${FeatureName}/domain/usecases/get_${FeatureName}_by_id_usecase.dart';

/// Remote data source for the ${FeaturePascal} feature.
///
/// Deliberately unimplemented: override this provider with a real
/// implementation in main.dart or in a test's ``ProviderScope``.
final ${FeatureCamel}RemoteDataSourceProvider = Provider<${FeaturePascal}RemoteDataSource>((
  ref,
) {
  throw UnimplementedError(
    'Override this provider with a real '
    '${FeaturePascal}RemoteDataSource implementation.',
  );
});

/// Repository for the ${FeaturePascal} feature.
final ${FeatureCamel}RepositoryProvider = Provider<${FeaturePascal}Repository>((ref) {
  return ${FeaturePascal}RepositoryImpl(
    remoteDataSource: ref.watch(${FeatureCamel}RemoteDataSourceProvider),
  );
});

/// Use case that loads one ${FeaturePascal} by id.
final get${FeaturePascal}ByIdUseCaseProvider = Provider<Get${FeaturePascal}ByIdUseCase>((ref) {
  return Get${FeaturePascal}ByIdUseCase(ref.watch(${FeatureCamel}RepositoryProvider));
});
"@

Write-GeneratedFile "lib/features/$($FeatureName)/presentation/providers/$($FeatureName)_provider.dart" @"
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/session/session_providers.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/${FeatureName}/di/${FeatureName}_providers.dart';
import 'package:flutter_starter/features/${FeatureName}/domain/entities/${FeatureName}.dart';

/// UI state for the ${FeaturePascal} screen.
///
/// Per-user state follows [sessionEpochProvider]: sign-out, a forced logout
/// and the next sign-in reset it, so one user never sees what the previous
/// user loaded. Keep that for any state you add that belongs to a user.
final ${FeatureCamel}StateProvider =
    NotifierProvider<${FeaturePascal}Notifier, AsyncValue<${FeaturePascal}Entity?>>(
      ${FeaturePascal}Notifier.new,
    );

/// Loads a ${FeaturePascal} for the screen.
final class ${FeaturePascal}Notifier extends Notifier<AsyncValue<${FeaturePascal}Entity?>> {
  int _loadToken = 0;

  @override
  AsyncValue<${FeaturePascal}Entity?> build() {
    // Rebuilt - back to nothing loaded - whenever the session changes.
    ref.watch(sessionEpochProvider);
    _loadToken++;
    return const AsyncData(null);
  }

  /// Loads the ${FeaturePascal} identified by [id].
  Future<void> load(String id) async {
    final epoch = ref.read(sessionEpochProvider);
    final token = ++_loadToken;
    state = const AsyncLoading();
    final result = await ref.read(get${FeaturePascal}ByIdUseCaseProvider)(id);
    // Only the newest load in the current session may publish a result.
    if (!ref.mounted ||
        epoch != ref.read(sessionEpochProvider) ||
        token != _loadToken) {
      return;
    }
    state = result.when(
      success: AsyncData.new,
      failureCallback: (failure) => AsyncError(failure, StackTrace.current),
    );
  }
}
"@

Write-GeneratedFile "lib/features/$($FeatureName)/presentation/screens/$($FeatureName)_screen.dart" @"
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/localization/localization_extensions.dart';
import 'package:flutter_starter/features/${FeatureName}/presentation/providers/${FeatureName}_provider.dart';
import 'package:material_ui/material_ui.dart';

/// Screen showing a single ${FeaturePascal}.
class ${FeaturePascal}Screen extends ConsumerWidget {
  /// Creates a [${FeaturePascal}Screen] for [id].
  const ${FeaturePascal}Screen({required this.id, super.key});

  /// Identifier of the ${FeaturePascal} to display.
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(${FeatureCamel}StateProvider);

    return Scaffold(
      // l10n-literal-ok: generated placeholder - add an ARB key for the title
      appBar: AppBar(title: const Text('${FeaturePascal}')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: state.when(
          data: (entity) => Text(entity?.id ?? 'Not loaded'),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Text('`${context.l10n.error}: `$error'),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => ref.read(${FeatureCamel}StateProvider.notifier).load(id),
        child: const Icon(Icons.refresh),
      ),
    );
  }
}
"@

Write-GeneratedFile "lib/features/$($FeatureName)/routing/$($FeatureName)_routes.dart" @"
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/features/${FeatureName}/presentation/screens/${FeatureName}_screen.dart';
import 'package:go_router/go_router.dart';

/// Path of the ${FeaturePascal} screen.
///
/// Move this and the route name below into ``AppRoutes``
/// (``lib/core/routing/app_routes.dart``) when you register the route, so
/// navigation uses the same constants as every other screen.
const String ${FeatureCamel}RoutePath = '/${FeatureParam}';

/// Name of the ${FeaturePascal} route.
const String ${FeatureCamel}RouteName = '${FeatureParam}';

/// Builds the route of the screen, reachable once signed in.
///
/// Nothing registers it yet. Add a call to this function to ``buildAppRoutes``
/// in ``lib/core/routing/routes_registry.dart``: a route that is not registered
/// there is a 404.
GoRoute build${FeaturePascal}Route(Ref ref) {
  return GoRoute(
    path: ${FeatureCamel}RoutePath,
    name: ${FeatureCamel}RouteName,
    builder: (context, state) =>
        ${FeaturePascal}Screen(id: state.uri.queryParameters['id'] ?? '1'),
  );
}
"@

Write-GeneratedFile "test/features/$($FeatureName)/$($FeatureName)_repository_impl_test.dart" @"
import 'package:flutter_starter/core/errors/exceptions.dart';
import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/${FeatureName}/data/datasources/${FeatureName}_remote_datasource.dart';
import 'package:flutter_starter/features/${FeatureName}/data/repositories/${FeatureName}_repository_impl.dart';
import 'package:flutter_starter/features/${FeatureName}/domain/entities/${FeatureName}.dart';
import 'package:flutter_starter/features/${FeatureName}/domain/repositories/${FeatureName}_repository.dart';
import 'package:flutter_starter/features/${FeatureName}/domain/usecases/get_${FeatureName}_by_id_usecase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Mock${FeaturePascal}RemoteDataSource extends Mock
    implements ${FeaturePascal}RemoteDataSource {}

class _Mock${FeaturePascal}Repository extends Mock
    implements ${FeaturePascal}Repository {}

void main() {
  group('${FeaturePascal}Entity', () {
    test('exposes its id and compares by id', () {
      for (final id in ['first', 'second']) {
        final entity = ${FeaturePascal}Entity(id: id);
        expect(entity.id, id);
        expect(entity.props, [id]);
        expect(entity, ${FeaturePascal}Entity(id: id));
        expect(entity, isNot(${FeaturePascal}Entity(id: '`${id}_other')));
      }
    });
  });

  group('Get${FeaturePascal}ByIdUseCase', () {
    test('delegates the id and preserves success and failure results', () async {
      final repository = _Mock${FeaturePascal}Repository();
      final useCase = Get${FeaturePascal}ByIdUseCase(repository);
      for (final expected in <Result<${FeaturePascal}Entity>>[
        const Success(${FeaturePascal}Entity(id: 'found')),
        const ResultFailure(NetworkFailure('offline')),
      ]) {
        when(() => repository.getById('requested-id'))
            .thenAnswer((_) async => expected);
        expect(await useCase('requested-id'), same(expected));
        verify(() => repository.getById('requested-id')).called(1);
      }
    });
  });

  group('${FeaturePascal}RepositoryImpl', () {
    test('returns Success when the data source returns JSON', () async {
      final remote = _Mock${FeaturePascal}RemoteDataSource();
      when(() => remote.fetchById('1')).thenAnswer((_) async => {'id': '1'});

      final repository = ${FeaturePascal}RepositoryImpl(remoteDataSource: remote);
      final result = await repository.getById('1');

      expect(result.isSuccess, isTrue);
      expect(result.dataOrNull?.id, '1');
    });

    test('returns a Failure when the data source throws', () async {
      final remote = _Mock${FeaturePascal}RemoteDataSource();
      when(() => remote.fetchById('1')).thenThrow(
        const NetworkException('boom'),
      );

      final repository = ${FeaturePascal}RepositoryImpl(remoteDataSource: remote);
      final result = await repository.getById('1');

      expect(result.isFailure, isTrue);
      expect(result.errorOrNull, 'boom');
    });
  });
}
"@

Write-GeneratedFile "test/features/$($FeatureName)/$($FeatureName)_provider_test.dart" @"
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/session/session_providers.dart';
import 'package:flutter_starter/features/${FeatureName}/data/datasources/${FeatureName}_remote_datasource.dart';
import 'package:flutter_starter/features/${FeatureName}/di/${FeatureName}_providers.dart';
import 'package:flutter_starter/features/${FeatureName}/presentation/providers/${FeatureName}_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Mock${FeaturePascal}RemoteDataSource extends Mock
    implements ${FeaturePascal}RemoteDataSource {}

ProviderContainer _container(${FeaturePascal}RemoteDataSource remote) {
  final container = ProviderContainer(
    overrides: [${FeatureCamel}RemoteDataSourceProvider.overrideWithValue(remote)],
  );
  addTearDown(container.dispose);
  final subscription = container.listen(${FeatureCamel}StateProvider, (_, _) {});
  addTearDown(subscription.close);
  return container;
}

void main() {
  group('${FeaturePascal}Notifier', () {
    test('a session change resets what the previous user loaded', () async {
      final remote = _Mock${FeaturePascal}RemoteDataSource();
      when(() => remote.fetchById('1')).thenAnswer((_) async => {'id': '1'});
      final container = _container(remote);

      await container.read(${FeatureCamel}StateProvider.notifier).load('1');
      expect(container.read(${FeatureCamel}StateProvider).value?.id, '1');

      // What sign-out, a forced logout and sign-in do.
      container.read(sessionGenerationProvider).invalidate();

      expect(container.read(${FeatureCamel}StateProvider).value, isNull);
    });

    test('a load that outlives its session is dropped', () async {
      final remote = _Mock${FeaturePascal}RemoteDataSource();
      final reply = Completer<Map<String, dynamic>>();
      when(() => remote.fetchById('1')).thenAnswer((_) => reply.future);
      final container = _container(remote);

      final load = container.read(${FeatureCamel}StateProvider.notifier).load('1');
      container.read(sessionGenerationProvider).invalidate();
      // The screen rebuilds on the new session before the reply lands.
      expect(container.read(${FeatureCamel}StateProvider).value, isNull);
      reply.complete({'id': '1'});
      await load;

      expect(container.read(${FeatureCamel}StateProvider).value, isNull);
    });

    for (final olderFails in [false, true]) {
      test(olderFails
          ? 'an older failure cannot replace the newest entity'
          : 'an older success cannot replace the newest entity', () async {
        final remote = _Mock${FeaturePascal}RemoteDataSource();
        final older = Completer<Map<String, dynamic>>();
        final newer = Completer<Map<String, dynamic>>();
        when(() => remote.fetchById('old')).thenAnswer((_) => older.future);
        when(() => remote.fetchById('new')).thenAnswer((_) => newer.future);
        final container = _container(remote);
        final notifier = container.read(${FeatureCamel}StateProvider.notifier);
        final oldLoad = notifier.load('old');
        final newLoad = notifier.load('new');
        newer.complete({'id': 'new'});
        await newLoad;
        if (olderFails) {
          older.completeError(Exception('old request failed'));
        } else {
          older.complete({'id': 'old'});
        }
        await oldLoad;
        final state = container.read(${FeatureCamel}StateProvider);
        expect(state.hasError, isFalse);
        expect(state.value?.id, 'new');
      });
    }

    test('an older success cannot erase the newest failure', () async {
      final remote = _Mock${FeaturePascal}RemoteDataSource();
      final older = Completer<Map<String, dynamic>>();
      final newer = Completer<Map<String, dynamic>>();
      when(() => remote.fetchById('old')).thenAnswer((_) => older.future);
      when(() => remote.fetchById('new')).thenAnswer((_) => newer.future);
      final container = _container(remote);
      final notifier = container.read(${FeatureCamel}StateProvider.notifier);
      final oldLoad = notifier.load('old');
      final newLoad = notifier.load('new');
      newer.completeError(Exception('new request failed'));
      await newLoad;
      final newestError = container.read(${FeatureCamel}StateProvider).error;
      expect(newestError, isNotNull);
      older.complete({'id': 'old'});
      await oldLoad;
      expect(container.read(${FeatureCamel}StateProvider).error, same(newestError));
    });

    test('an older completion cannot end the newest pending load', () async {
      final remote = _Mock${FeaturePascal}RemoteDataSource();
      final older = Completer<Map<String, dynamic>>();
      final newer = Completer<Map<String, dynamic>>();
      when(() => remote.fetchById('old')).thenAnswer((_) => older.future);
      when(() => remote.fetchById('new')).thenAnswer((_) => newer.future);
      final container = _container(remote);
      final notifier = container.read(${FeatureCamel}StateProvider.notifier);
      final oldLoad = notifier.load('old');
      final newLoad = notifier.load('new');
      older.complete({'id': 'old'});
      await oldLoad;
      expect(container.read(${FeatureCamel}StateProvider).isLoading, isTrue);
      newer.complete({'id': 'new'});
      await newLoad;
      expect(container.read(${FeatureCamel}StateProvider).value?.id, 'new');
    });
    test('a load that outlives its container is dropped', () async {
      final remote = _Mock${FeaturePascal}RemoteDataSource();
      final reply = Completer<Map<String, dynamic>>();
      when(() => remote.fetchById('1')).thenAnswer((_) => reply.future);
      final container = ProviderContainer(
        overrides: [${FeatureCamel}RemoteDataSourceProvider.overrideWithValue(remote)],
      );
      final subscription = container.listen(${FeatureCamel}StateProvider, (_, _) {});
      final load = container.read(${FeatureCamel}StateProvider.notifier).load('1');
      subscription.close();
      container.dispose();
      reply.complete({'id': '1'});
      await expectLater(load, completes);
    });
  });
}
"@


# The templates write imports in the order that is sorted for the package name
# `flutter_starter`. After a rename (`my_app` sorts after `flutter_test`) that
# order trips `directives_ordering`, so the analyzer, not this script, sorts
# them. The formatter, likewise, decides where
# long generated lines wrap, so the result satisfies
# `dart format --set-exit-if-changed` for any name length.
if (Get-Command dart -ErrorAction SilentlyContinue) {
    dart fix --apply --code=directives_ordering $BaseDir | Out-Null
    dart fix --apply --code=directives_ordering $TestDir | Out-Null
    dart format $BaseDir $TestDir | Out-Null
} else {
    Write-Warning "dart not on PATH; run 'dart fix --apply --code=directives_ordering' and 'dart format' on $BaseDir $TestDir"
}

Write-Host "Feature $FeatureName created:"
Write-Host "  $BaseDir"
Write-Host "  $TestDir"
Write-Host "Next: flutter analyze && flutter test $TestDir"
