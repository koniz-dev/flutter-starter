import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/localization/localization_service.dart';
import 'package:flutter_starter/core/localization/localized_formatters.dart';
import 'package:flutter_starter/core/routing/app_routes.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/tasks/di/tasks_providers.dart';
import 'package:flutter_starter/features/tasks/domain/entities/task.dart';
import 'package:flutter_starter/features/tasks/domain/repositories/tasks_repository.dart';
import 'package:flutter_starter/features/tasks/domain/usecases/create_task_usecase.dart';
import 'package:flutter_starter/features/tasks/domain/usecases/get_all_tasks_usecase.dart';
import 'package:flutter_starter/features/tasks/domain/usecases/get_task_by_id_usecase.dart';
import 'package:flutter_starter/features/tasks/domain/usecases/update_task_usecase.dart';
import 'package:flutter_starter/features/tasks/presentation/screens/task_detail_screen.dart';
import 'package:flutter_starter/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../../../helpers/test_fixtures.dart';

class MockGetTaskByIdUseCase extends Mock implements GetTaskByIdUseCase {}

class MockCreateTaskUseCase extends Mock implements CreateTaskUseCase {}

class MockUpdateTaskUseCase extends Mock implements UpdateTaskUseCase {}

class MockGetAllTasksUseCase extends Mock implements GetAllTasksUseCase {}

class MockTasksRepository extends Mock implements TasksRepository {}

Widget createTestWidget({
  required Widget child,
  dynamic overrides,
  Locale? locale,
}) {
  // Create a simple GoRouter for navigation (needed for context.pop())
  // Use a builder function to ensure router is properly initialized
  final router = GoRouter(
    initialLocation: AppRoutes.tasks,
    routes: [
      GoRoute(path: AppRoutes.tasks, builder: (context, state) => child),
    ],
  );

  return ProviderScope(
    // Override type is not exported from riverpod package.
    // When overrides is provided, it's already List<Override> from
    // provider.overrideWithValue(). When null, we pass an empty list.
    // Runtime type is correct.
    // ignore: argument_type_not_assignable
    overrides: overrides ?? <Never>[],
    child: MaterialApp.router(
      routerConfig: router,
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: LocalizationService.supportedLocales,
    ),
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(createTask());
  });

  group('TaskDetailScreen', () {
    late MockGetTaskByIdUseCase mockGetTaskByIdUseCase;
    late MockCreateTaskUseCase mockCreateTaskUseCase;
    late MockUpdateTaskUseCase mockUpdateTaskUseCase;
    late MockGetAllTasksUseCase mockGetAllTasksUseCase;

    setUp(() {
      mockGetTaskByIdUseCase = MockGetTaskByIdUseCase();
      mockCreateTaskUseCase = MockCreateTaskUseCase();
      mockUpdateTaskUseCase = MockUpdateTaskUseCase();
      mockGetAllTasksUseCase = MockGetAllTasksUseCase();
      // Default mock for getAllTasksUseCase (needed by tasksNotifierProvider)
      when(
        () => mockGetAllTasksUseCase(),
      ).thenAnswer((_) async => const Success<List<Task>>([]));
    });

    Widget createWidgetWithOverrides(Widget child, dynamic overrides) {
      return createTestWidget(child: child, overrides: overrides);
    }

    group('creating new task', () {
      testWidgets('should display form for new task', (tester) async {
        // Arrange
        when(
          () => mockCreateTaskUseCase(
            title: any(named: 'title'),
            description: any(named: 'description'),
          ),
        ).thenAnswer((_) async => Success(createTask()));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        // Act
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Add Task'), findsOneWidget);
        expect(find.text('Title'), findsOneWidget);
        expect(find.text('Description'), findsOneWidget);
      });

      testWidgets('should create task when save is tapped', (tester) async {
        // Arrange
        when(
          () => mockCreateTaskUseCase(
            title: any(named: 'title'),
            description: any(named: 'description'),
          ),
        ).thenAnswer((_) async => Success(createTask()));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        await tester.pumpAndSettle(const Duration(seconds: 5));

        // Act
        await tester.enterText(find.byType(TextFormField).first, 'New Task');
        await tester.tap(find.byIcon(Icons.save));
        // Use timeout to prevent hanging
        await tester.pumpAndSettle(const Duration(seconds: 5));

        // Assert
        verify(
          () => mockCreateTaskUseCase(
            title: any(named: 'title'),
            description: any(named: 'description'),
          ),
        ).called(1);
      });

      testWidgets('should validate required title field', (tester) async {
        // Arrange
        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        await tester.pumpAndSettle();

        // Act
        await tester.tap(find.byIcon(Icons.save));
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Please enter a task title'), findsOneWidget);
        verifyNever(
          () => mockCreateTaskUseCase(
            title: any(named: 'title'),
            description: any(named: 'description'),
          ),
        );
      });
    });

    group('editing existing task', () {
      testWidgets('should display loading indicator while loading task', (
        tester,
      ) async {
        // Arrange
        final task = createTask(id: 'task-1');
        final completer = Completer<Result<Task?>>();
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) => completer.future);

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        // Act - pump to allow initState to run and start loading
        await tester.pump();

        // Assert - should show loading indicator
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        // Complete the async operation
        completer.complete(Success(task));
        await tester.pumpAndSettle();
      });

      testWidgets('should display task details when loaded', (tester) async {
        // Arrange
        final task = createTask(id: 'task-1', description: 'Test Description');
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => Success(task));
        when(
          () => mockUpdateTaskUseCase(any()),
        ).thenAnswer((_) async => Success(task));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        // Act
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Edit Task'), findsOneWidget);
        expect(find.text('Test Task'), findsOneWidget);
        expect(find.text('Test Description'), findsOneWidget);
      });

      testWidgets('should display error when task not found', (tester) async {
        // Arrange
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => const Success(null));

        await tester.pumpWidget(
          createWidgetWithOverrides(
            const TaskDetailScreen(taskId: 'non-existent'),
            [
              getTaskByIdUseCaseProvider.overrideWithValue(
                mockGetTaskByIdUseCase,
              ),
              createTaskUseCaseProvider.overrideWithValue(
                mockCreateTaskUseCase,
              ),
              updateTaskUseCaseProvider.overrideWithValue(
                mockUpdateTaskUseCase,
              ),
              getAllTasksUseCaseProvider.overrideWithValue(
                mockGetAllTasksUseCase,
              ),
            ],
          ),
        );

        // Act
        await tester.pumpAndSettle();

        // Assert
        expect(
          find.text(lookupAppLocalizations(const Locale('en')).failureNotFound),
          findsOneWidget,
        );
        // Retrying a lookup for a missing task cannot help, so not-found
        // offers Back instead.
        expect(find.text('Retry'), findsNothing);
        expect(find.text('Back'), findsOneWidget);
      });

      testWidgets('should display error when loading fails', (tester) async {
        // Arrange
        const failure = CacheFailure('Failed to load task');
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => const ResultFailure(failure));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        // Act
        await tester.pumpAndSettle();

        // Assert
        expect(
          find.text(lookupAppLocalizations(const Locale('en')).failureStorage),
          findsOneWidget,
        );
        expect(find.text('Retry'), findsOneWidget);
      });

      testWidgets('should retry loading when retry button is tapped', (
        tester,
      ) async {
        // Arrange
        const failure = CacheFailure('Failed to load task');
        final task = createTask(id: 'task-1');
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => const ResultFailure(failure));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        await tester.pumpAndSettle(const Duration(seconds: 5));

        // Set up for success on retry
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => Success(task));

        // Act
        await tester.tap(find.text('Retry'));
        // Use timeout to prevent hanging
        await tester.pumpAndSettle(const Duration(seconds: 5));

        // Assert
        expect(find.text('Edit Task'), findsOneWidget);
        verify(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).called(greaterThan(1));
      });

      testWidgets('should update task when save is tapped', (tester) async {
        // Arrange
        final originalTask = createTask(
          id: 'task-1',
          title: 'Original Title',
          description: 'Original Description',
        );
        final updatedTask = createTask(
          id: 'task-1',
          title: 'Updated Title',
          description: 'Updated Description',
        );
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => Success(originalTask));
        when(
          () => mockUpdateTaskUseCase(any()),
        ).thenAnswer((_) async => Success(updatedTask));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        await tester.pumpAndSettle();

        // Act - Update title
        await tester.enterText(
          find.byType(TextFormField).first,
          'Updated Title',
        );
        await tester.pump();
        // Update description if there's a second field
        final textFields = find.byType(TextFormField);
        if (textFields.evaluate().length > 1) {
          await tester.enterText(textFields.at(1), 'Updated Description');
          await tester.pump();
        }
        await tester.tap(find.byIcon(Icons.save));
        await tester.pumpAndSettle(const Duration(seconds: 5));

        // Assert
        verify(() => mockUpdateTaskUseCase(any())).called(1);
      });

      // The screen no longer stamps `updatedAt`.
      // This drives the real `UpdateTaskUseCase` over a fake repository, so the
      // timestamp asserted is the one production code actually persists - a
      // mocked use case would pass whether or not the stamp survived the move.
      testWidgets(
        'persists an advanced updatedAt without the screen minting one',
        (tester) async {
          // Arrange
          final originalTask = createTask(
            id: 'task-1',
            title: 'Original Title',
            description: 'Original Description',
            createdAt: DateTime(2024),
            updatedAt: DateTime(2024, 1, 2),
          );
          final mockRepository = MockTasksRepository();
          when(() => mockRepository.updateTask(any())).thenAnswer(
            (invocation) async =>
                Success(invocation.positionalArguments.first as Task),
          );
          when(
            () => mockGetTaskByIdUseCase(any<String>()),
          ).thenAnswer((_) async => Success(originalTask));

          await tester.pumpWidget(
            createWidgetWithOverrides(
              const TaskDetailScreen(taskId: 'task-1'),
              [
                getTaskByIdUseCaseProvider.overrideWithValue(
                  mockGetTaskByIdUseCase,
                ),
                createTaskUseCaseProvider.overrideWithValue(
                  mockCreateTaskUseCase,
                ),
                updateTaskUseCaseProvider.overrideWithValue(
                  UpdateTaskUseCase(mockRepository),
                ),
                getAllTasksUseCaseProvider.overrideWithValue(
                  mockGetAllTasksUseCase,
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();

          // Act
          await tester.enterText(
            find.byType(TextFormField).first,
            'Updated Title',
          );
          await tester.pump();
          await tester.tap(find.byIcon(Icons.save));
          await tester.pumpAndSettle(const Duration(seconds: 5));

          // Assert
          final persisted =
              verify(
                    () => mockRepository.updateTask(captureAny()),
                  ).captured.single
                  as Task;
          expect(persisted.title, 'Updated Title');
          expect(
            persisted.updatedAt.isAfter(originalTask.updatedAt),
            isTrue,
            reason:
                'updatedAt must advance: ${persisted.updatedAt} vs '
                '${originalTask.updatedAt}',
          );
          expect(persisted.createdAt, originalTask.createdAt);
          expect(persisted.id, originalTask.id);
        },
      );

      testWidgets('should validate title when updating task', (tester) async {
        // Arrange
        final task = createTask(id: 'task-1', title: 'Original Title');
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => Success(task));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        await tester.pumpAndSettle();

        // Act - Clear title and try to save
        await tester.enterText(find.byType(TextFormField).first, '');
        await tester.tap(find.byIcon(Icons.save));
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Please enter a task title'), findsOneWidget);
        verifyNever(() => mockUpdateTaskUseCase(any()));
      });

      // A whitespace-only title used to pass
      // the raw-text validator and be saved as "".
      testWidgets('rejects a whitespace-only title when updating task', (
        tester,
      ) async {
        final task = createTask(id: 'task-1', title: 'Original Title');
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => Success(task));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextFormField).first, '   ');
        await tester.tap(find.byIcon(Icons.save));
        await tester.pumpAndSettle();

        expect(find.text('Please enter a task title'), findsOneWidget);
        verifyNever(() => mockUpdateTaskUseCase(any()));
      });

      testWidgets('should handle update task failure', (tester) async {
        // Arrange
        final task = createTask(id: 'task-1');
        const failure = CacheFailure('Failed to update task');
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => Success(task));
        when(
          () => mockUpdateTaskUseCase(any()),
        ).thenAnswer((_) async => const ResultFailure(failure));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        await tester.pumpAndSettle();

        // Act
        await tester.tap(find.byIcon(Icons.save));
        await tester.pumpAndSettle(const Duration(seconds: 5));

        // Assert - Should show error (implementation dependent)
        verify(() => mockUpdateTaskUseCase(any())).called(1);
      });

      testWidgets('should display task with null description', (tester) async {
        // Arrange
        final task = createTask(id: 'task-1');
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => Success(task));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        // Act
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Edit Task'), findsOneWidget);
        expect(find.text('Test Task'), findsOneWidget);
      });

      testWidgets('should handle create task failure', (tester) async {
        // Arrange
        const failure = CacheFailure('Failed to create task');
        when(
          () => mockCreateTaskUseCase(
            title: any(named: 'title'),
            description: any(named: 'description'),
          ),
        ).thenAnswer((_) async => const ResultFailure(failure));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        await tester.pumpAndSettle();

        // Act
        await tester.enterText(find.byType(TextFormField).first, 'New Task');
        await tester.tap(find.byIcon(Icons.save));
        await tester.pumpAndSettle(const Duration(seconds: 5));

        // Assert
        verify(
          () => mockCreateTaskUseCase(
            title: any(named: 'title'),
            description: any(named: 'description'),
          ),
        ).called(1);
      });

      // A failed create used to be dropped on
      // the floor - the screen popped (or, here, just sat silently) and the
      // failure only reached the list behind it.
      testWidgets('a failed create keeps the typed text and shows the error', (
        tester,
      ) async {
        when(
          () => mockCreateTaskUseCase(
            title: any(named: 'title'),
            description: any(named: 'description'),
          ),
        ).thenAnswer(
          (_) async => const ResultFailure(CacheFailure('disk full')),
        );

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextFormField).first, 'New Task');
        await tester.tap(find.byIcon(Icons.save));
        await tester.pumpAndSettle();

        expect(find.byType(TaskDetailScreen), findsOneWidget);
        expect(find.text('New Task'), findsOneWidget);
        expect(
          find.text(lookupAppLocalizations(const Locale('en')).failureStorage),
          findsOneWidget,
        );
      });

      testWidgets('should handle cancel button in create mode', (tester) async {
        // Arrange
        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        await tester.pumpAndSettle();

        // Act - Look for back button or cancel
        final backButton = find.byIcon(Icons.arrow_back);
        if (backButton.evaluate().isNotEmpty) {
          await tester.tap(backButton);
          await tester.pumpAndSettle();
        }

        // Assert - Should not create task
        verifyNever(
          () => mockCreateTaskUseCase(
            title: any(named: 'title'),
            description: any(named: 'description'),
          ),
        );
      });

      // This test used to assert nothing - it
      // tapped back only if a back button happened to exist, and the shared
      // single-route harness never gives it one. It now opens the detail from
      // a list route, so Back always exists, and asserts the outcome.
      testWidgets('should handle cancel button in edit mode', (tester) async {
        // Arrange
        final task = createTask(id: 'task-1');
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => Success(task));
        const listMarker = Key('tasks-list-placeholder');
        final router = GoRouter(
          initialLocation: AppRoutes.tasks,
          routes: [
            GoRoute(
              path: AppRoutes.tasks,
              builder: (context, state) =>
                  const Scaffold(key: listMarker, body: SizedBox()),
            ),
            GoRoute(
              path: '${AppRoutes.tasks}/:id',
              builder: (context, state) =>
                  TaskDetailScreen(taskId: state.pathParameters['id']),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              getTaskByIdUseCaseProvider.overrideWithValue(
                mockGetTaskByIdUseCase,
              ),
              createTaskUseCaseProvider.overrideWithValue(
                mockCreateTaskUseCase,
              ),
              updateTaskUseCaseProvider.overrideWithValue(
                mockUpdateTaskUseCase,
              ),
              getAllTasksUseCaseProvider.overrideWithValue(
                mockGetAllTasksUseCase,
              ),
            ],
            child: MaterialApp.router(
              routerConfig: router,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              supportedLocales: LocalizationService.supportedLocales,
            ),
          ),
        );
        unawaited(router.push('${AppRoutes.tasks}/task-1'));
        await tester.pumpAndSettle();
        expect(find.byType(TaskDetailScreen), findsOneWidget);

        // Act - Modify task and then cancel
        await tester.enterText(find.byType(TextFormField).first, 'Modified');
        await tester.pump();
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();

        // Assert - the edit is discarded and the route popped
        verifyNever(() => mockUpdateTaskUseCase(any()));
        expect(find.byType(TaskDetailScreen), findsNothing);
        expect(find.byKey(listMarker), findsOneWidget);
      });

      testWidgets('should display task details card with all fields', (
        tester,
      ) async {
        // Arrange
        final task = createTask(
          id: 'task-1',
          description: 'Test Description',
          isCompleted: true,
          createdAt: DateTime(2024, 1, 15, 10, 30),
          updatedAt: DateTime(2024, 1, 16, 14, 45),
        );
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => Success(task));
        when(
          () => mockUpdateTaskUseCase(any()),
        ).thenAnswer((_) async => Success(task));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        // Act
        await tester.pumpAndSettle();

        // Assert - Check that task details card is displayed
        expect(find.byType(Card), findsOneWidget);
        // Check for detail rows (status, createdAt, updatedAt)
        expect(find.byIcon(Icons.check_circle), findsWidgets);
        expect(find.byIcon(Icons.calendar_today), findsWidgets);
        expect(find.byIcon(Icons.update), findsWidgets);
      });

      // The label of each detail row had a fixed width, so at a large text
      // size it overflowed the row and squeezed the value to nothing.
      for (final (size, scale) in [
        (const Size(320, 568), 3.0),
        (const Size(360, 640), 2.0),
      ]) {
        testWidgets('the detail rows fit at ${size.width.toInt()}dp and '
            '${scale}x text', (tester) async {
          tester.view
            ..physicalSize = size
            ..devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final task = createTask(
            id: 'task-1',
            isCompleted: true,
            createdAt: DateTime(2024, 1, 15, 10, 30),
            updatedAt: DateTime(2024, 1, 16, 14, 45),
          );
          when(
            () => mockGetTaskByIdUseCase(any<String>()),
          ).thenAnswer((_) async => Success(task));

          await tester.pumpWidget(
            createWidgetWithOverrides(
              const TaskDetailScreen(taskId: 'task-1'),
              [
                getTaskByIdUseCaseProvider.overrideWithValue(
                  mockGetTaskByIdUseCase,
                ),
                createTaskUseCaseProvider.overrideWithValue(
                  mockCreateTaskUseCase,
                ),
                updateTaskUseCaseProvider.overrideWithValue(
                  mockUpdateTaskUseCase,
                ),
                getAllTasksUseCaseProvider.overrideWithValue(
                  mockGetAllTasksUseCase,
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();
          // The details card is below the fields; build it by scrolling.
          await tester.scrollUntilVisible(
            find.byIcon(Icons.update),
            200,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();

          expect(find.byIcon(Icons.update), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('should display incomplete status for incomplete task', (
        tester,
      ) async {
        // Arrange
        final task = createTask(id: 'task-1');
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => Success(task));
        when(
          () => mockUpdateTaskUseCase(any()),
        ).thenAnswer((_) async => Success(task));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        // Act
        await tester.pumpAndSettle();

        // Assert - Should show incomplete status
        expect(find.byType(Card), findsOneWidget);
        expect(find.byIcon(Icons.check_circle), findsWidgets);
      });

      testWidgets('should clear the description when it is emptied', (
        tester,
      ) async {
        // Arrange
        final task = createTask(
          id: 'task-1',
          description: 'Original Description',
        );
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => Success(task));
        when(
          () => mockUpdateTaskUseCase(any()),
        ).thenAnswer((_) async => Success(task));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        await tester.pumpAndSettle();

        // Act - clear the description field and save. No `if` around the
        // edit: if the field is not there, the test must fail, not pass.
        final textFields = find.byType(TextFormField);
        expect(textFields, findsNWidgets(2));
        expect(find.text('Original Description'), findsOneWidget);
        await tester.enterText(textFields.at(1), '');
        await tester.pump();
        await tester.tap(find.byIcon(Icons.save));
        await tester.pumpAndSettle(const Duration(seconds: 5));

        // Assert - capture the argument. Verifying the call count alone
        // cannot tell a cleared description from a kept one.
        final saved =
            verify(() => mockUpdateTaskUseCase(captureAny())).captured.single
                as Task;
        expect(saved.description, isNull);
        expect(saved.title, task.title);
        expect(saved.id, task.id);
      });

      testWidgets('should keep a description that was not cleared', (
        tester,
      ) async {
        // Arrange
        final task = createTask(
          id: 'task-1',
          description: 'Original Description',
        );
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => Success(task));
        when(
          () => mockUpdateTaskUseCase(any()),
        ).thenAnswer((_) async => Success(task));

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        await tester.pumpAndSettle();

        // Act
        await tester.tap(find.byIcon(Icons.save));
        await tester.pumpAndSettle(const Duration(seconds: 5));

        // Assert
        final saved =
            verify(() => mockUpdateTaskUseCase(captureAny())).captured.single
                as Task;
        expect(saved.description, 'Original Description');
      });

      testWidgets('popping before the load resolves throws nothing', (
        tester,
      ) async {
        // Arrange
        final completer = Completer<Result<Task?>>();
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) => completer.future);

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsWidgets);

        // Act - leave the screen while the load is still in flight, then let
        // it resolve. Both text controllers are disposed by now.
        await tester.pumpWidget(const SizedBox.shrink());
        completer.complete(Success(createTask(id: 'task-1')));
        await tester.pump();
        await tester.pump();

        // Assert - no `setState() called after dispose()` and no
        // `TextEditingController used after being disposed`.
        expect(tester.takeException(), isNull);
      });

      testWidgets('popping before a failed load resolves throws nothing', (
        tester,
      ) async {
        // Arrange
        final completer = Completer<Result<Task?>>();
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) => completer.future);

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );
        await tester.pump();

        // Act
        await tester.pumpWidget(const SizedBox.shrink());
        completer.complete(
          const ResultFailure<Task?>(CacheFailure('Storage error')),
        );
        await tester.pump();
        await tester.pump();

        // Assert
        expect(tester.takeException(), isNull);
      });

      for (final (outcome, resolved) in [
        ('fails', const ResultFailure<Task>(CacheFailure('Storage error'))),
        ('succeeds', Success(createTask(id: 'task-1'))),
      ]) {
        testWidgets('leaving while a save is in flight that then $outcome '
            'throws nothing', (tester) async {
          final save = Completer<Result<Task>>();
          when(
            () => mockGetTaskByIdUseCase(any<String>()),
          ).thenAnswer((_) async => Success(createTask(id: 'task-1')));
          when(
            () => mockUpdateTaskUseCase(any()),
          ).thenAnswer((_) => save.future);

          await tester.pumpWidget(
            createWidgetWithOverrides(
              const TaskDetailScreen(taskId: 'task-1'),
              [
                getTaskByIdUseCaseProvider.overrideWithValue(
                  mockGetTaskByIdUseCase,
                ),
                createTaskUseCaseProvider.overrideWithValue(
                  mockCreateTaskUseCase,
                ),
                updateTaskUseCaseProvider.overrideWithValue(
                  mockUpdateTaskUseCase,
                ),
                getAllTasksUseCaseProvider.overrideWithValue(
                  mockGetAllTasksUseCase,
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(Icons.save));
          await tester.pump();
          verify(() => mockUpdateTaskUseCase(any())).called(1);

          // Leave the screen with the save still in flight, then resolve it.
          await tester.pumpWidget(const SizedBox.shrink());
          save.complete(resolved);
          await tester.pump();
          await tester.pump();

          // Without the mounted check after the await: `setState() called
          // after dispose()` on a failure, a deactivated context on success.
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('should show loading indicator in AppBar when saving', (
        tester,
      ) async {
        // Arrange
        final task = createTask(id: 'task-1');
        final completer = Completer<Result<Task>>();
        when(
          () => mockGetTaskByIdUseCase(any<String>()),
        ).thenAnswer((_) async => Success(task));
        when(
          () => mockUpdateTaskUseCase(any()),
        ).thenAnswer((_) => completer.future);

        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(taskId: 'task-1'), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        await tester.pumpAndSettle();

        // Act - Tap save button
        await tester.tap(find.byIcon(Icons.save));
        await tester.pump(); // Don't settle, keep it loading

        // Assert - Should show loading indicator in AppBar
        expect(find.byType(CircularProgressIndicator), findsWidgets);

        // Complete the operation
        completer.complete(Success(task));
        await tester.pumpAndSettle();
      });

      testWidgets('should handle retry when taskId is null', (tester) async {
        // Arrange
        await tester.pumpWidget(
          createWidgetWithOverrides(const TaskDetailScreen(), [
            getTaskByIdUseCaseProvider.overrideWithValue(
              mockGetTaskByIdUseCase,
            ),
            createTaskUseCaseProvider.overrideWithValue(mockCreateTaskUseCase),
            updateTaskUseCaseProvider.overrideWithValue(mockUpdateTaskUseCase),
            getAllTasksUseCaseProvider.overrideWithValue(
              mockGetAllTasksUseCase,
            ),
          ]),
        );

        await tester.pumpAndSettle();

        // Act - Should not show retry button for new task
        // (retry is only shown when there's an error loading existing task)
        expect(find.text('Retry'), findsNothing);
      });

      for (final locale in [
        const Locale('en', 'US'),
        const Locale('vi', 'VN'),
      ]) {
        testWidgets('formats both detail timestamps for $locale', (
          tester,
        ) async {
          // Arrange
          final task = createTask(
            id: 'task-1',
            createdAt: DateTime(2024, 3, 15, 9, 5),
            updatedAt: DateTime(2024, 3, 16, 14, 30),
          );
          when(
            () => mockGetTaskByIdUseCase(any<String>()),
          ).thenAnswer((_) async => Success(task));
          when(
            () => mockUpdateTaskUseCase(any()),
          ).thenAnswer((_) async => Success(task));

          await tester.pumpWidget(
            createTestWidget(
              locale: locale,
              child: const TaskDetailScreen(taskId: 'task-1'),
              overrides: [
                getTaskByIdUseCaseProvider.overrideWithValue(
                  mockGetTaskByIdUseCase,
                ),
                createTaskUseCaseProvider.overrideWithValue(
                  mockCreateTaskUseCase,
                ),
                updateTaskUseCaseProvider.overrideWithValue(
                  mockUpdateTaskUseCase,
                ),
                getAllTasksUseCaseProvider.overrideWithValue(
                  mockGetAllTasksUseCase,
                ),
              ],
            ),
          );

          // Act
          await tester.pumpAndSettle();

          final resolvedLocale = Localizations.localeOf(
            tester.element(find.byType(TaskDetailScreen)),
          );
          expect(
            find.text(
              LocalizedFormatters.formatDateTime(
                task.createdAt,
                locale: resolvedLocale,
              ),
            ),
            findsOneWidget,
          );
          expect(
            find.text(
              LocalizedFormatters.formatDateTime(
                task.updatedAt,
                locale: resolvedLocale,
              ),
            ),
            findsOneWidget,
          );
          if (locale.languageCode == 'vi') {
            expect(find.text('15/3/2024 9:05'), findsOneWidget);
            expect(find.text('16/3/2024 14:30'), findsOneWidget);
          }
          expect(find.text('2024-03-15 09:05:00'), findsNothing);
          expect(find.text('2024-03-16 14:30:00'), findsNothing);
        });
      }
    });
  });
}
