#!/usr/bin/env bash
# Scaffolds a Clean Architecture feature slice under lib/features/, plus its
# mirrored test under test/features/.
#
# Usage: ./scripts/dev/create_feature.sh <feature_name>   # snake_case
#
# Output is kept byte-identical to scripts/dev/create_feature.ps1 and to
# `mason make feature_clean`: all three are generated from the same verified
# source. Whatever changes here changes there.
set -euo pipefail

if [ $# -ne 1 ] || [ -z "${1:-}" ]; then
    echo "Usage: ./scripts/dev/create_feature.sh <feature_name>" >&2
    exit 1
fi

FEATURE_NAME="$1"

if ! [[ "$FEATURE_NAME" =~ ^[a-z][a-z0-9]*(_[a-z0-9]+)*$ ]]; then
    echo "Error: feature name must be snake_case, got '$FEATURE_NAME'" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$ROOT"

BASE_DIR="lib/features/$FEATURE_NAME"
TEST_DIR="test/features/$FEATURE_NAME"

# -e follows a link; -L also refuses a dangling link before any writes.
if [ -e "$BASE_DIR" ] || [ -L "$BASE_DIR" ] ||
   [ -e "$TEST_DIR" ] || [ -L "$TEST_DIR" ]; then
    echo "Error: $BASE_DIR or $TEST_DIR already exists; refusing to overwrite" >&2
    exit 1
fi

# snake_case -> PascalCase (test_feature -> TestFeature)
FEATURE_PASCAL=$(echo "$FEATURE_NAME" | awk -F_ '{for(i=1;i<=NF;i++){$i=toupper(substr($i,1,1)) substr($i,2)}} 1' OFS="")
# PascalCase -> camelCase (TestFeature -> testFeature)
FEATURE_CAMEL="$(tr '[:upper:]' '[:lower:]' <<< "${FEATURE_PASCAL:0:1}")${FEATURE_PASCAL:1}"

# snake_case -> kebab-case for the URL (test_feature -> test-feature)
FEATURE_PARAM="${FEATURE_NAME//_/-}"

echo "Creating feature: $FEATURE_NAME"

mkdir -p \
    "$BASE_DIR/data/datasources" \
    "$BASE_DIR/data/models" \
    "$BASE_DIR/data/repositories" \
    "$BASE_DIR/di" \
    "$BASE_DIR/domain/entities" \
    "$BASE_DIR/domain/repositories" \
    "$BASE_DIR/domain/usecases" \
    "$BASE_DIR/presentation/providers" \
    "$BASE_DIR/presentation/screens" \
    "$BASE_DIR/routing" \
    "$TEST_DIR"

cat > "$BASE_DIR/domain/entities/${FEATURE_NAME}.dart" <<EOF
import 'package:equatable/equatable.dart';

/// Domain entity for the ${FEATURE_PASCAL} feature.
final class ${FEATURE_PASCAL}Entity extends Equatable {
  /// Creates a [${FEATURE_PASCAL}Entity] with the given [id].
  const ${FEATURE_PASCAL}Entity({required this.id});

  /// Stable identifier of this ${FEATURE_PASCAL}.
  final String id;

  @override
  List<Object?> get props => [id];
}
EOF

cat > "$BASE_DIR/domain/repositories/${FEATURE_NAME}_repository.dart" <<EOF
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/domain/entities/${FEATURE_NAME}.dart';

/// Data-layer contract for the ${FEATURE_PASCAL} feature.
abstract interface class ${FEATURE_PASCAL}Repository {
  /// Loads the [${FEATURE_PASCAL}Entity] identified by [id].
  Future<Result<${FEATURE_PASCAL}Entity>> getById(String id);
}
EOF

cat > "$BASE_DIR/domain/usecases/get_${FEATURE_NAME}_by_id_usecase.dart" <<EOF
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/domain/entities/${FEATURE_NAME}.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/domain/repositories/${FEATURE_NAME}_repository.dart';

/// Loads a single [${FEATURE_PASCAL}Entity] by id.
final class Get${FEATURE_PASCAL}ByIdUseCase {
  /// Creates a [Get${FEATURE_PASCAL}ByIdUseCase].
  const Get${FEATURE_PASCAL}ByIdUseCase(this._repository);

  final ${FEATURE_PASCAL}Repository _repository;

  /// Runs the use case for [id].
  Future<Result<${FEATURE_PASCAL}Entity>> call(String id) => _repository.getById(id);
}
EOF

cat > "$BASE_DIR/data/datasources/${FEATURE_NAME}_remote_datasource.dart" <<EOF
/// Remote source of raw ${FEATURE_PASCAL} data.
///
/// Implement this against \`ApiClient\` (see lib/core/network/), then
/// override the provider declared in the feature's \`di/\` directory.
abstract interface class ${FEATURE_PASCAL}RemoteDataSource {
  /// Fetches the raw JSON for [id].
  Future<Map<String, dynamic>> fetchById(String id);
}
EOF

cat > "$BASE_DIR/data/models/${FEATURE_NAME}_model.dart" <<EOF
import 'package:flutter_starter/features/${FEATURE_NAME}/domain/entities/${FEATURE_NAME}.dart';

/// Data-layer representation of a ${FEATURE_PASCAL}.
final class ${FEATURE_PASCAL}Model {
  /// Creates a [${FEATURE_PASCAL}Model] with the given [id].
  const ${FEATURE_PASCAL}Model({required this.id});

  /// Builds a [${FEATURE_PASCAL}Model] from decoded [json].
  factory ${FEATURE_PASCAL}Model.fromJson(Map<String, dynamic> json) {
    return ${FEATURE_PASCAL}Model(id: (json['id'] ?? '').toString());
  }

  /// Stable identifier of this ${FEATURE_PASCAL}.
  final String id;

  /// Converts this model into its domain entity.
  ${FEATURE_PASCAL}Entity toEntity() => ${FEATURE_PASCAL}Entity(id: id);
}
EOF

cat > "$BASE_DIR/data/repositories/${FEATURE_NAME}_repository_impl.dart" <<EOF
import 'package:flutter_starter/core/errors/exception_to_failure_mapper.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/data/datasources/${FEATURE_NAME}_remote_datasource.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/data/models/${FEATURE_NAME}_model.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/domain/entities/${FEATURE_NAME}.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/domain/repositories/${FEATURE_NAME}_repository.dart';

/// Default [${FEATURE_PASCAL}Repository] implementation.
final class ${FEATURE_PASCAL}RepositoryImpl implements ${FEATURE_PASCAL}Repository {
  /// Creates a [${FEATURE_PASCAL}RepositoryImpl].
  const ${FEATURE_PASCAL}RepositoryImpl({required this.remoteDataSource});

  /// Source of raw ${FEATURE_PASCAL} data.
  final ${FEATURE_PASCAL}RemoteDataSource remoteDataSource;

  @override
  Future<Result<${FEATURE_PASCAL}Entity>> getById(String id) async {
    try {
      final json = await remoteDataSource.fetchById(id);
      return Success(${FEATURE_PASCAL}Model.fromJson(json).toEntity());
    } on Exception catch (e) {
      return ResultFailure(ExceptionToFailureMapper.map(e));
    }
  }
}
EOF

cat > "$BASE_DIR/di/${FEATURE_NAME}_providers.dart" <<EOF
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/data/datasources/${FEATURE_NAME}_remote_datasource.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/data/repositories/${FEATURE_NAME}_repository_impl.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/domain/repositories/${FEATURE_NAME}_repository.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/domain/usecases/get_${FEATURE_NAME}_by_id_usecase.dart';

/// Remote data source for the ${FEATURE_PASCAL} feature.
///
/// Deliberately unimplemented: override this provider with a real
/// implementation in main.dart or in a test's \`ProviderScope\`.
final ${FEATURE_CAMEL}RemoteDataSourceProvider = Provider<${FEATURE_PASCAL}RemoteDataSource>((
  ref,
) {
  throw UnimplementedError(
    'Override this provider with a real '
    '${FEATURE_PASCAL}RemoteDataSource implementation.',
  );
});

/// Repository for the ${FEATURE_PASCAL} feature.
final ${FEATURE_CAMEL}RepositoryProvider = Provider<${FEATURE_PASCAL}Repository>((ref) {
  return ${FEATURE_PASCAL}RepositoryImpl(
    remoteDataSource: ref.watch(${FEATURE_CAMEL}RemoteDataSourceProvider),
  );
});

/// Use case that loads one ${FEATURE_PASCAL} by id.
final get${FEATURE_PASCAL}ByIdUseCaseProvider = Provider<Get${FEATURE_PASCAL}ByIdUseCase>((ref) {
  return Get${FEATURE_PASCAL}ByIdUseCase(ref.watch(${FEATURE_CAMEL}RepositoryProvider));
});
EOF

cat > "$BASE_DIR/presentation/providers/${FEATURE_NAME}_provider.dart" <<EOF
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/session/session_providers.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/di/${FEATURE_NAME}_providers.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/domain/entities/${FEATURE_NAME}.dart';

/// UI state for the ${FEATURE_PASCAL} screen.
///
/// Per-user state follows [sessionEpochProvider]: sign-out, a forced logout
/// and the next sign-in reset it, so one user never sees what the previous
/// user loaded. Keep that for any state you add that belongs to a user.
final ${FEATURE_CAMEL}StateProvider =
    NotifierProvider<${FEATURE_PASCAL}Notifier, AsyncValue<${FEATURE_PASCAL}Entity?>>(
      ${FEATURE_PASCAL}Notifier.new,
    );

/// Loads a ${FEATURE_PASCAL} for the screen.
final class ${FEATURE_PASCAL}Notifier extends Notifier<AsyncValue<${FEATURE_PASCAL}Entity?>> {
  int _loadToken = 0;

  @override
  AsyncValue<${FEATURE_PASCAL}Entity?> build() {
    // Rebuilt - back to nothing loaded - whenever the session changes.
    ref.watch(sessionEpochProvider);
    _loadToken++;
    return const AsyncData(null);
  }

  /// Loads the ${FEATURE_PASCAL} identified by [id].
  Future<void> load(String id) async {
    final epoch = ref.read(sessionEpochProvider);
    final token = ++_loadToken;
    state = const AsyncLoading();
    final result = await ref.read(get${FEATURE_PASCAL}ByIdUseCaseProvider)(id);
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
EOF

cat > "$BASE_DIR/presentation/screens/${FEATURE_NAME}_screen.dart" <<EOF
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/localization/localization_extensions.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/presentation/providers/${FEATURE_NAME}_provider.dart';
import 'package:material_ui/material_ui.dart';

/// Screen showing a single ${FEATURE_PASCAL}.
class ${FEATURE_PASCAL}Screen extends ConsumerWidget {
  /// Creates a [${FEATURE_PASCAL}Screen] for [id].
  const ${FEATURE_PASCAL}Screen({required this.id, super.key});

  /// Identifier of the ${FEATURE_PASCAL} to display.
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(${FEATURE_CAMEL}StateProvider);

    return Scaffold(
      // l10n-literal-ok: generated placeholder - add an ARB key for the title
      appBar: AppBar(title: const Text('${FEATURE_PASCAL}')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: state.when(
          data: (entity) => Text(entity?.id ?? 'Not loaded'),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Text('\${context.l10n.error}: \$error'),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => ref.read(${FEATURE_CAMEL}StateProvider.notifier).load(id),
        child: const Icon(Icons.refresh),
      ),
    );
  }
}
EOF

cat > "$BASE_DIR/routing/${FEATURE_NAME}_routes.dart" <<EOF
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/presentation/screens/${FEATURE_NAME}_screen.dart';
import 'package:go_router/go_router.dart';

/// Path of the ${FEATURE_PASCAL} screen.
///
/// Move this and the route name below into \`AppRoutes\`
/// (\`lib/core/routing/app_routes.dart\`) when you register the route, so
/// navigation uses the same constants as every other screen.
const String ${FEATURE_CAMEL}RoutePath = '/${FEATURE_PARAM}';

/// Name of the ${FEATURE_PASCAL} route.
const String ${FEATURE_CAMEL}RouteName = '${FEATURE_PARAM}';

/// Builds the route of the screen, reachable once signed in.
///
/// Nothing registers it yet. Add a call to this function to \`buildAppRoutes\`
/// in \`lib/core/routing/routes_registry.dart\`: a route that is not registered
/// there is a 404.
GoRoute build${FEATURE_PASCAL}Route(Ref ref) {
  return GoRoute(
    path: ${FEATURE_CAMEL}RoutePath,
    name: ${FEATURE_CAMEL}RouteName,
    builder: (context, state) =>
        ${FEATURE_PASCAL}Screen(id: state.uri.queryParameters['id'] ?? '1'),
  );
}
EOF

cat > "$TEST_DIR/${FEATURE_NAME}_repository_impl_test.dart" <<EOF
import 'package:flutter_starter/core/errors/exceptions.dart';
import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/data/datasources/${FEATURE_NAME}_remote_datasource.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/data/repositories/${FEATURE_NAME}_repository_impl.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/domain/entities/${FEATURE_NAME}.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/domain/repositories/${FEATURE_NAME}_repository.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/domain/usecases/get_${FEATURE_NAME}_by_id_usecase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Mock${FEATURE_PASCAL}RemoteDataSource extends Mock
    implements ${FEATURE_PASCAL}RemoteDataSource {}

class _Mock${FEATURE_PASCAL}Repository extends Mock
    implements ${FEATURE_PASCAL}Repository {}

void main() {
  group('${FEATURE_PASCAL}Entity', () {
    test('exposes its id and compares by id', () {
      for (final id in ['first', 'second']) {
        final entity = ${FEATURE_PASCAL}Entity(id: id);
        expect(entity.id, id);
        expect(entity.props, [id]);
        expect(entity, ${FEATURE_PASCAL}Entity(id: id));
        expect(entity, isNot(${FEATURE_PASCAL}Entity(id: '\${id}_other')));
      }
    });
  });

  group('Get${FEATURE_PASCAL}ByIdUseCase', () {
    test('delegates the id and preserves success and failure results', () async {
      final repository = _Mock${FEATURE_PASCAL}Repository();
      final useCase = Get${FEATURE_PASCAL}ByIdUseCase(repository);
      for (final expected in <Result<${FEATURE_PASCAL}Entity>>[
        const Success(${FEATURE_PASCAL}Entity(id: 'found')),
        const ResultFailure(NetworkFailure('offline')),
      ]) {
        when(() => repository.getById('requested-id'))
            .thenAnswer((_) async => expected);
        expect(await useCase('requested-id'), same(expected));
        verify(() => repository.getById('requested-id')).called(1);
      }
    });
  });

  group('${FEATURE_PASCAL}RepositoryImpl', () {
    test('returns Success when the data source returns JSON', () async {
      final remote = _Mock${FEATURE_PASCAL}RemoteDataSource();
      when(() => remote.fetchById('1')).thenAnswer((_) async => {'id': '1'});

      final repository = ${FEATURE_PASCAL}RepositoryImpl(remoteDataSource: remote);
      final result = await repository.getById('1');

      expect(result.isSuccess, isTrue);
      expect(result.dataOrNull?.id, '1');
    });

    test('returns a Failure when the data source throws', () async {
      final remote = _Mock${FEATURE_PASCAL}RemoteDataSource();
      when(() => remote.fetchById('1')).thenThrow(
        const NetworkException('boom'),
      );

      final repository = ${FEATURE_PASCAL}RepositoryImpl(remoteDataSource: remote);
      final result = await repository.getById('1');

      expect(result.isFailure, isTrue);
      expect(result.errorOrNull, 'boom');
    });
  });
}
EOF

cat > "$TEST_DIR/${FEATURE_NAME}_provider_test.dart" <<EOF
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/session/session_providers.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/data/datasources/${FEATURE_NAME}_remote_datasource.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/di/${FEATURE_NAME}_providers.dart';
import 'package:flutter_starter/features/${FEATURE_NAME}/presentation/providers/${FEATURE_NAME}_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Mock${FEATURE_PASCAL}RemoteDataSource extends Mock
    implements ${FEATURE_PASCAL}RemoteDataSource {}

ProviderContainer _container(${FEATURE_PASCAL}RemoteDataSource remote) {
  final container = ProviderContainer(
    overrides: [${FEATURE_CAMEL}RemoteDataSourceProvider.overrideWithValue(remote)],
  );
  addTearDown(container.dispose);
  final subscription = container.listen(${FEATURE_CAMEL}StateProvider, (_, _) {});
  addTearDown(subscription.close);
  return container;
}

void main() {
  group('${FEATURE_PASCAL}Notifier', () {
    test('a session change resets what the previous user loaded', () async {
      final remote = _Mock${FEATURE_PASCAL}RemoteDataSource();
      when(() => remote.fetchById('1')).thenAnswer((_) async => {'id': '1'});
      final container = _container(remote);

      await container.read(${FEATURE_CAMEL}StateProvider.notifier).load('1');
      expect(container.read(${FEATURE_CAMEL}StateProvider).value?.id, '1');

      // What sign-out, a forced logout and sign-in do.
      container.read(sessionGenerationProvider).invalidate();

      expect(container.read(${FEATURE_CAMEL}StateProvider).value, isNull);
    });

    test('a load that outlives its session is dropped', () async {
      final remote = _Mock${FEATURE_PASCAL}RemoteDataSource();
      final reply = Completer<Map<String, dynamic>>();
      when(() => remote.fetchById('1')).thenAnswer((_) => reply.future);
      final container = _container(remote);

      final load = container.read(${FEATURE_CAMEL}StateProvider.notifier).load('1');
      container.read(sessionGenerationProvider).invalidate();
      // The screen rebuilds on the new session before the reply lands.
      expect(container.read(${FEATURE_CAMEL}StateProvider).value, isNull);
      reply.complete({'id': '1'});
      await load;

      expect(container.read(${FEATURE_CAMEL}StateProvider).value, isNull);
    });

    for (final olderFails in [false, true]) {
      test(olderFails
          ? 'an older failure cannot replace the newest entity'
          : 'an older success cannot replace the newest entity', () async {
        final remote = _Mock${FEATURE_PASCAL}RemoteDataSource();
        final older = Completer<Map<String, dynamic>>();
        final newer = Completer<Map<String, dynamic>>();
        when(() => remote.fetchById('old')).thenAnswer((_) => older.future);
        when(() => remote.fetchById('new')).thenAnswer((_) => newer.future);
        final container = _container(remote);
        final notifier = container.read(${FEATURE_CAMEL}StateProvider.notifier);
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
        final state = container.read(${FEATURE_CAMEL}StateProvider);
        expect(state.hasError, isFalse);
        expect(state.value?.id, 'new');
      });
    }

    test('an older success cannot erase the newest failure', () async {
      final remote = _Mock${FEATURE_PASCAL}RemoteDataSource();
      final older = Completer<Map<String, dynamic>>();
      final newer = Completer<Map<String, dynamic>>();
      when(() => remote.fetchById('old')).thenAnswer((_) => older.future);
      when(() => remote.fetchById('new')).thenAnswer((_) => newer.future);
      final container = _container(remote);
      final notifier = container.read(${FEATURE_CAMEL}StateProvider.notifier);
      final oldLoad = notifier.load('old');
      final newLoad = notifier.load('new');
      newer.completeError(Exception('new request failed'));
      await newLoad;
      final newestError = container.read(${FEATURE_CAMEL}StateProvider).error;
      expect(newestError, isNotNull);
      older.complete({'id': 'old'});
      await oldLoad;
      expect(container.read(${FEATURE_CAMEL}StateProvider).error, same(newestError));
    });

    test('an older completion cannot end the newest pending load', () async {
      final remote = _Mock${FEATURE_PASCAL}RemoteDataSource();
      final older = Completer<Map<String, dynamic>>();
      final newer = Completer<Map<String, dynamic>>();
      when(() => remote.fetchById('old')).thenAnswer((_) => older.future);
      when(() => remote.fetchById('new')).thenAnswer((_) => newer.future);
      final container = _container(remote);
      final notifier = container.read(${FEATURE_CAMEL}StateProvider.notifier);
      final oldLoad = notifier.load('old');
      final newLoad = notifier.load('new');
      older.complete({'id': 'old'});
      await oldLoad;
      expect(container.read(${FEATURE_CAMEL}StateProvider).isLoading, isTrue);
      newer.complete({'id': 'new'});
      await newLoad;
      expect(container.read(${FEATURE_CAMEL}StateProvider).value?.id, 'new');
    });
    test('a load that outlives its container is dropped', () async {
      final remote = _Mock${FEATURE_PASCAL}RemoteDataSource();
      final reply = Completer<Map<String, dynamic>>();
      when(() => remote.fetchById('1')).thenAnswer((_) => reply.future);
      final container = ProviderContainer(
        overrides: [${FEATURE_CAMEL}RemoteDataSourceProvider.overrideWithValue(remote)],
      );
      final subscription = container.listen(${FEATURE_CAMEL}StateProvider, (_, _) {});
      final load = container.read(${FEATURE_CAMEL}StateProvider.notifier).load('1');
      subscription.close();
      container.dispose();
      reply.complete({'id': '1'});
      await expectLater(load, completes);
    });
  });
}
EOF


# The templates write imports in the order that is sorted for the package name
# `flutter_starter`. After a rename (`my_app` sorts after `flutter_test`) that
# order trips `directives_ordering`, so the analyzer, not this script, sorts
# them. The formatter, likewise, decides where
# long generated lines wrap, so the result satisfies
# `dart format --set-exit-if-changed` for any name length.
if command -v dart >/dev/null 2>&1; then
    dart fix --apply --code=directives_ordering "$BASE_DIR" > /dev/null
    dart fix --apply --code=directives_ordering "$TEST_DIR" > /dev/null
    dart format "$BASE_DIR" "$TEST_DIR" > /dev/null
else
    echo "Warning: dart not on PATH; run 'dart fix --apply --code=directives_ordering' and 'dart format' on $BASE_DIR $TEST_DIR" >&2
fi

echo "Feature $FEATURE_NAME created:"
echo "  $BASE_DIR"
echo "  $TEST_DIR"
echo "Next: flutter analyze && flutter test $TEST_DIR"
