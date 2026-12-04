import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/session/session_providers.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/tasks/di/tasks_providers.dart';
import 'package:flutter_starter/features/tasks/domain/entities/task.dart';
import 'package:flutter_starter/features/tasks/domain/usecases/delete_task_usecase.dart';
import 'package:flutter_starter/features/tasks/domain/usecases/get_all_tasks_usecase.dart';
import 'package:flutter_starter/features/tasks/presentation/providers/tasks_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
class _Get extends Mock implements GetAllTasksUseCase {}
class _Delete extends Mock implements DeleteTaskUseCase {}
class _Epoch extends SessionEpochNotifier { @override int build()=>0; }
void main() {
  test('retired mutation cannot write a failure into the new session', () async {
    final get = _Get(); final delete = _Delete();
    final pending = Completer<Result<void>>();
    when(get.call).thenAnswer((_) async => const Success<List<Task>>([]));
    when(() => delete('old-task')).thenAnswer((_) => pending.future);
    final c=ProviderContainer(overrides:[
      sessionEpochProvider.overrideWith(_Epoch.new),
      getAllTasksUseCaseProvider.overrideWithValue(get),
      deleteTaskUseCaseProvider.overrideWithValue(delete),
    ]);
    addTearDown(c.dispose);
    final n=c.read(tasksProvider.notifier); await pumpEventQueue();
    final operation=n.deleteTask('old-task');
    c.read(sessionEpochProvider.notifier).state++;
    await pumpEventQueue();
    expect(c.read(tasksProvider).error, isNull);
    expect(c.read(tasksProvider.notifier), same(n));
    pending.complete(const ResultFailure(CacheFailure('OLD_SESSION_FAILURE')));
    await operation; await pumpEventQueue();
    print('NEW_SESSION_ERROR=${c.read(tasksProvider).error}');
    expect(c.read(tasksProvider).error,isNull);
  });
}
