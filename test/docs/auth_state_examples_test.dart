// api-integration.md's AuthGuard and auth/providers.md's userProvider show an
// adopter how to read the session from a widget or a provider. Both once read
// a use case through a FutureProvider, which answers once: the guard stayed
// on its signed-out child after sign-in, and the user stayed after sign-out.
// The examples below are the documented ones, quoted line for line, and are
// driven through a real sign-in and sign-out.

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter/core/di/providers.dart';
import 'package:flutter_starter/core/routing/routes_registry.dart';
import 'package:flutter_starter/core/routing/session_status.dart';
import 'package:flutter_starter/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:flutter_starter/features/auth/data/models/auth_response_model.dart';
import 'package:flutter_starter/features/auth/data/models/user_model.dart';
import 'package:flutter_starter/features/auth/di/auth_providers.dart';
import 'package:flutter_starter/features/auth/domain/entities/user.dart';
import 'package:flutter_starter/features/auth/presentation/providers/auth_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/in_memory_stores.dart';

class _Remote extends Mock implements AuthRemoteDataSource {}

// BEGIN AuthGuard
class AuthGuard extends ConsumerWidget {
  const AuthGuard({
    required this.authenticatedChild,
    required this.unauthenticatedChild,
    super.key,
  });

  final Widget authenticatedChild;
  final Widget unauthenticatedChild;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The session the router redirect reads. Watching it rebuilds the guard
    // on sign-in and sign-out; a use case called once would not.
    return switch (ref.watch(sessionStatusProvider)) {
      SessionStatus.restoring => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      SessionStatus.signedIn => authenticatedChild,
      SessionStatus.signedOut => unauthenticatedChild,
    };
  }
}
// END AuthGuard

// BEGIN userProvider
final userProvider = Provider<User?>(
  (ref) => ref.watch(authNotifierProvider.select((state) => state.user)),
);
// END userProvider

/// The code between the BEGIN/END [name] markers in this file.
String _quoted(String source, String name) {
  final match = RegExp(
    '// BEGIN $name\\n(.*?)\\n// END $name',
    dotAll: true,
  ).firstMatch(source);
  expect(match, isNotNull, reason: 'BEGIN/END $name markers not found');
  return match!.group(1)!;
}

/// The fenced block in [markdown] holding [declaration], from that line to
/// the end of the fence, imports excluded.
String _documented(String markdown, String declaration) {
  final start = markdown.indexOf(declaration);
  expect(start, isNot(-1), reason: '`$declaration` not found');
  return markdown.substring(start, markdown.indexOf('\n```', start));
}

void main() {
  final source = File(
    'test/docs/auth_state_examples_test.dart',
  ).readAsStringSync();

  test('api-integration.md quotes AuthGuard as this test runs it', () {
    final doc = File('docs/api/examples/api-integration.md').readAsStringSync();
    expect(
      _documented(doc, 'class AuthGuard'),
      _quoted(source, 'AuthGuard'),
    );
  });

  test('auth/providers.md quotes userProvider as this test runs it', () {
    final doc = File('docs/api/features/auth/providers.md').readAsStringSync();
    expect(
      _documented(doc, 'final userProvider'),
      _quoted(source, 'userProvider'),
    );
  });

  testWidgets('the documented AuthGuard and userProvider follow sign-in and '
      'sign-out', (tester) async {
    final remote = _Remote();
    when(() => remote.login('doc@example.com', 'password123')).thenAnswer(
      (_) async => const AuthResponseModel(
        user: UserModel(id: 'doc-user', email: 'doc@example.com'),
        token: 'doc-access',
        refreshToken: 'doc-refresh',
      ),
    );
    when(
      () => remote.logout(
        refreshToken: any(named: 'refreshToken'),
        accessToken: any(named: 'accessToken'),
      ),
    ).thenAnswer((_) async {});
    final container = ProviderContainer(
      overrides: [
        ...authModuleOverrides,
        storageServiceProvider.overrideWithValue(InMemoryStorage()),
        tokenStoreProvider.overrideWithValue(InMemoryTokenStore()),
        authRemoteDataSourceProvider.overrideWithValue(remote),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => Column(
              children: [
                Text('user: ${ref.watch(userProvider)?.email}'),
                const Expanded(
                  child: AuthGuard(
                    authenticatedChild: Text('signed in'),
                    unauthenticatedChild: Text('signed out'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => container.read(sessionRestorationProvider.future),
    );
    await tester.pump();
    expect(find.text('signed out'), findsOneWidget);
    expect(find.text('user: null'), findsOneWidget);

    await tester.runAsync(
      () => container
          .read(authNotifierProvider.notifier)
          .login('doc@example.com', 'password123'),
    );
    await tester.pump();
    expect(find.text('signed in'), findsOneWidget);
    expect(find.text('user: doc@example.com'), findsOneWidget);

    await tester.runAsync(
      () => container.read(authNotifierProvider.notifier).logout(),
    );
    await tester.pump();
    expect(find.text('signed out'), findsOneWidget);
    expect(find.text('user: null'), findsOneWidget);
  });
}
