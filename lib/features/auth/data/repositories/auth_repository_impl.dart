import 'dart:async';

import 'package:flutter_starter/core/contracts/network_contracts.dart';
import 'package:flutter_starter/core/contracts/state_boundary_contracts.dart';
import 'package:flutter_starter/core/contracts/storage_contracts.dart';
import 'package:flutter_starter/core/errors/dio_exception_mapper.dart';
import 'package:flutter_starter/core/errors/exception_to_failure_mapper.dart';
import 'package:flutter_starter/core/errors/exceptions.dart';
import 'package:flutter_starter/core/errors/failures.dart';
import 'package:flutter_starter/core/localization/failure_localizations.dart';
import 'package:flutter_starter/core/session/session_generation.dart';
import 'package:flutter_starter/core/utils/result.dart';
import 'package:flutter_starter/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:flutter_starter/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:flutter_starter/features/auth/data/models/auth_response_model.dart';
import 'package:flutter_starter/features/auth/domain/auth_error_codes.dart';
import 'package:flutter_starter/features/auth/domain/entities/user.dart';
import 'package:flutter_starter/features/auth/domain/repositories/auth_repository.dart';

/// Implementation of authentication repository
class AuthRepositoryImpl implements AuthRepository {
  /// Creates an [AuthRepositoryImpl] with the given [remoteDataSource] and
  /// [localDataSource]
  AuthRepositoryImpl({
    required this.remoteDataSource,
    required this.localDataSource,
    this.httpCache,
    this.sessionSink,
    SessionGeneration? sessionGeneration,
    this.pendingLogoutLimit = const Duration(seconds: 30),
  }) : sessionGeneration = sessionGeneration ?? SessionGeneration();

  /// How long a sign-in waits for previous local session writes or teardown
  /// before it fails with [AuthErrorCodes.signOutInProgress].
  final Duration pendingLogoutLimit;

  /// Remote data source for API calls
  final AuthRemoteDataSource remoteDataSource;

  /// Local data source for caching
  final AuthLocalDataSource localDataSource;

  /// Locally persisted HTTP response cache, cleared on logout.
  ///
  /// Optional so existing call sites keep compiling; production wiring
  /// supplies it from `apiClientProvider`.
  final IHttpResponseCache? httpCache;

  /// Drops the old visible session after its local data is discarded.
  ///
  /// Optional for standalone repositories; the configured app supplies the
  /// same non-throwing adapter that handles transport session termination.
  final ISessionTerminationSink? sessionSink;

  /// Which sign-in the credentials on this device belong to.
  ///
  /// Shared with `AuthInterceptor` via `sessionGenerationProvider`. Every
  /// method here that replaces or removes the credential set advances it, and
  /// [refreshToken] - the only method that persists a token it did not itself
  /// ask the user for - checks it before writing.
  ///
  /// Optional in the constructor so existing call sites keep compiling; a
  /// repository given its own counter still guards its own writes, it just
  /// cannot see terminations raised by the interceptor.
  final SessionGeneration sessionGeneration;

  /// What a login or register body the app cannot parse fails with.
  ///
  /// The generated `fromJson` throws a `TypeError` (an [Error], not an
  /// [Exception]) for an int user id or a missing `token`; it is caught and
  /// reported as this. Nothing has been cached at that point: parsing
  /// happens before the first write.
  static const _unreadableResponse = ServerFailure(
    'The server sent a response this app could not read.',
    code: 'INVALID_AUTH_RESPONSE',
  );

  /// What a refresh body the app cannot parse fails with.
  ///
  /// Same cause as [_unreadableResponse], or a 2xx body that does not parse
  /// at all (see [_mapRefreshFailure]). An [UnknownFailure], not a
  /// [ServerFailure], on purpose: `AuthInterceptor` keeps the session only for
  /// transport trouble, and a body that cannot be read will not read better
  /// next time, so the session ends (fail closed).
  static const _unreadableRefreshResponse = UnknownFailure(
    'The server sent a token refresh response this app could not read.',
    code: 'INVALID_AUTH_RESPONSE',
  );

  /// Maps a failed sign-in or registration.
  ///
  /// An [AuthFailure] here is the server rejecting the credentials the user
  /// just typed - a 401 from the login endpoint - not a session that ended.
  /// It is tagged [FailureCodes.invalidCredentials] so the screen says so
  /// instead of rendering `failureAuth`, "your session has ended".
  static Failure _signInFailure(Exception exception) {
    final failure = ExceptionToFailureMapper.map(exception);
    if (failure is! AuthFailure) return failure;
    return AuthFailure(
      failure.message,
      code: FailureCodes.invalidCredentials,
    );
  }

  @override
  Future<Result<User>> login(String email, String password) =>
      _signIn(() => remoteDataSource.login(email, password));

  @override
  Future<Result<User>> register(String email, String password, String name) =>
      _signIn(() => remoteDataSource.register(email, password, name));

  /// Signs in through [request] ([login] and [register]).
  Future<Result<User>> _signIn(
    Future<AuthResponseModel> Function() request,
  ) async {
    // Synchronously, before any await: a different credential set is about
    // to land, so a refresh already in flight belongs to the session being
    // replaced, and a logout called right after this one ends this sign-in.
    // Capture our own epoch before notifying listeners: a listener can start
    // another sign-in synchronously and must not lend its epoch to this one.
    final generation = sessionGeneration.current + 1;
    sessionGeneration.invalidate();
    // A logout still tearing down would delete what this sign-in stores.
    if (!await _afterPendingLogouts()) {
      return const ResultFailure(_signOutInProgress);
    }
    if (!sessionGeneration.isCurrent(generation)) {
      return const ResultFailure(_signInSessionEnded);
    }
    try {
      final authResponse = await request();
      return await _persistSignIn(authResponse, generation);
    } on Exception catch (e) {
      return ResultFailure(_signInFailure(e));
    } on Object catch (_) {
      return const ResultFailure(_unreadableResponse);
    }
  }

  static const _signInSessionEnded = UnknownFailure(
    'Session ended while the sign-in was in flight',
    code: AuthErrorCodes.sessionTerminated,
  );

  static const _signOutInProgress = UnknownFailure(
    'Still finishing the previous local session; try again',
    code: AuthErrorCodes.signOutInProgress,
  );

  /// Logs the current user out.
  ///
  /// The local teardown - [AuthLocalDataSource.clearCache] (the cached user
  /// and every token) and the HTTP response cache - is **unconditional**: it
  /// runs whatever the best-effort server call does, and each step runs even
  /// when another fails or is absent, so an unreachable server or one failed
  /// step never leaves a credential on the device.
  ///
  /// The returned [Result] reports a remote failure, so an unreachable server
  /// is not mistaken for a clean server-side sign-out. A local failure wins
  /// over a remote one: a session still on the device is the more serious.
  @override
  Future<Result<void>> logout() {
    // Registered before `_logout` invalidates, so a sign-in started by a
    // session listener already sees it.
    final done = Completer<void>();
    sessionGeneration.trackTeardown(done.future);
    final run = _logout();
    done.complete(run.then<void>((_) {}));
    return run;
  }

  /// Waits until no previous local mutation or logout is pending, including
  /// `AuthInterceptor`'s forced teardown, and false after [pendingLogoutLimit].
  ///
  /// A teardown deletes whatever credentials are stored when its steps run,
  /// so a sign-in must not store its own while any teardown is running.
  Future<bool> _afterPendingLogouts() =>
      sessionGeneration.teardownsSettled(pendingLogoutLimit);

  Future<Result<void>> _logout() async {
    // Synchronously, before any await: a refresh already in flight is stale
    // from this instant and must not re-persist the pair being removed.
    sessionGeneration.invalidate();

    // Read before the teardown deletes it, so the server can revoke it. A
    // failed read still signs out. `on Object` here and below: an Error must
    // not skip the teardown either.
    String? refreshToken;
    try {
      refreshToken = await localDataSource.getRefreshToken();
    } on Object {
      refreshToken = null;
    }

    String? accessToken;
    try {
      accessToken = await localDataSource.getToken();
    } on Object {
      accessToken = null;
    }

    // Each step is guarded on its own and none returns early, so a failing
    // step never skips the next (as in `AuthInterceptor._logoutUser()`). The
    // first failure is the one reported.
    Object? localError;

    try {
      await localDataSource.clearCache();
    } on Object catch (e) {
      localError = e;
    }

    // Cached HTTP bodies are local session state too - drop them with the
    // rest of it, or the next sign-in can be served the previous user's
    // responses.
    final cache = httpCache;
    if (cache != null) {
      try {
        await cache.clearCache();
      } on Object catch (e) {
        localError ??= e;
      }
    }

    // Clear local state before waiting on the network: a server that never
    // answers must not leave a restorable session on the device. The token
    // captured above still lets the server revoke the original credential.
    Object? remoteError;
    try {
      await remoteDataSource.logout(
        refreshToken: refreshToken,
        accessToken: accessToken,
      );
    } on Object catch (e) {
      remoteError = e;
    }

    // A session still sitting on the device outranks an unreachable server,
    // so a local failure is reported in preference to a remote one.
    if (localError != null) {
      return ResultFailure(_asFailure(localError));
    }
    if (remoteError != null) {
      return ResultFailure(_asFailure(remoteError));
    }
    return const Success(null);
  }

  /// Maps anything thrown to a [Failure].
  ///
  /// [ExceptionToFailureMapper] only accepts an [Exception]; logout has to
  /// survive an [Error] too, so those are reported as [UnknownFailure] rather
  /// than escaping a method whose whole job is to not leave a session behind.
  static Failure _asFailure(Object error) => error is Exception
      ? ExceptionToFailureMapper.map(error)
      : UnknownFailure('Unexpected error: $error', code: 'UNKNOWN_ERROR');

  /// The user of the session this device can actually use, or null.
  ///
  /// Requires a non-empty access token **as well as** the cached user blob:
  /// they live in different stores, and a forced logout can clear the token
  /// while the blob survives a failed removal. The blob alone would boot a
  /// tokenless device into the authenticated shell.
  ///
  /// The token is read first and deliberately not inspected beyond
  /// "present and non-empty" - see [isAuthenticated].
  @override
  Future<Result<User?>> getCurrentUser() async {
    try {
      final waited = Stopwatch()..start();
      while (true) {
        final left = pendingLogoutLimit - waited.elapsed;
        if (!await sessionGeneration.persistenceSettled(left)) {
          return const ResultFailure(_signOutInProgress);
        }
        // An empty barrier can resolve before a queued remote response reserves
        // its persistence. Recheck synchronously before capturing a read epoch.
        if (!sessionGeneration.hasPendingPersistence) break;
      }
      final generation = sessionGeneration.current;
      final token = await localDataSource.getToken();
      if (!sessionGeneration.isCurrent(generation)) {
        return const ResultFailure(_signInSessionEnded);
      }
      if (token == null || token.isEmpty) {
        return const Success(null);
      }
      final User? user;
      try {
        user = await localDataSource.getCachedUser();
      } on Object catch (error) {
        // Generated JSON casts can throw Error, not just Exception. Neither
        // case may leave bearer credentials behind a signed-out restore.
        return await _discardUnrestorableSession(generation, readError: error);
      }
      if (!sessionGeneration.isCurrent(generation)) {
        return const ResultFailure(_signInSessionEnded);
      }
      if (user == null) return await _discardUnrestorableSession(generation);
      return Success(user);
    } on Object catch (error) {
      return ResultFailure(_asFailure(error));
    }
  }

  /// Evicts an orphaned credential set without waiting on a remote logout.
  ///
  /// Register before invalidating, as logout does: in-flight refreshes become
  /// stale immediately, and the next sign-in waits for every local removal.
  /// A stale restore must never remove a newer sign-in's credentials.
  Future<Result<User?>> _discardUnrestorableSession(
    int generation, {
    Object? readError,
  }) async {
    if (!sessionGeneration.isCurrent(generation)) {
      return const ResultFailure(_signInSessionEnded);
    }
    final done = Completer<void>();
    sessionGeneration
      ..trackTeardown(done.future)
      ..invalidate();
    Object? cleanupError;
    try {
      try {
        await localDataSource.clearCache();
      } on Object catch (error) {
        cleanupError = error;
      }
      try {
        await httpCache?.clearCache();
      } on Object catch (error) {
        cleanupError ??= error;
      }
    } finally {
      done.complete();
    }
    final error = cleanupError ?? readError;
    return error == null
        ? const Success(null)
        : ResultFailure(_asFailure(error));
  }

  /// Whether a usable session is present on this device.
  ///
  /// Defined as `getCurrentUser() != null`, so the boot path (which reads the
  /// user) and every guard (which reads this predicate) cannot disagree.
  ///
  /// "Present and non-empty" is the whole test. Whether the token is *expired*
  /// is not decidable here: [ITokenStore] holds opaque strings with no expiry
  /// metadata, and only the server can answer it. An expired token therefore
  /// reports a session, and the 401 refresh flow resolves it - see
  /// `AuthNotifier.restoreSession` for the reasoning behind that choice.
  @override
  Future<Result<bool>> isAuthenticated() async {
    final result = await getCurrentUser();
    return switch (result) {
      Success<User?>(:final data) => Success(data != null),
      ResultFailure<User?>(:final failure) => ResultFailure<bool>(failure),
    };
  }

  /// Stores a sign-in's user and credentials, checking before each write
  /// that the session [generation] is still current.
  ///
  /// A logout, a forced logout or another sign-in during the round trip ends
  /// this attempt's session, and its writes must not land after that. A stale
  /// attempt fails with [AuthErrorCodes.sessionTerminated]. Before reserving a
  /// local mutation it clears nothing. Once reserved, its entire write and
  /// rollback are tracked so a newer sign-in cannot persist until both settle.
  /// A write already in flight when the session ended may still land; rollback
  /// runs afterwards, and the token store orders or repairs late token writes.
  Future<Result<User>> _persistSignIn(
    AuthResponseModel authResponse,
    int generation,
  ) async {
    // The discarded tokens are not revoked: the server session they belong
    // to expires on its own.
    const stale = ResultFailure<User>(_signInSessionEnded);
    if (!sessionGeneration.isCurrent(generation)) return stale;
    final done = Completer<void>();
    final persistence = sessionGeneration.trackPersistence(done.future);
    try {
      // Refreshes may have started against the old credentials while the
      // remote sign-in request was pending. End those before replacing them.
      // Reserve before notifying listeners so their sign-ins wait for us.
      final persistenceGeneration = generation + 1;
      sessionGeneration.invalidate();
      if (!sessionGeneration.isCurrent(persistenceGeneration)) return stale;
      Result<User> result;
      try {
        result = await _writeSignIn(authResponse, persistenceGeneration);
      } on Object catch (error) {
        if (sessionGeneration.isCurrent(persistenceGeneration)) {
          sessionGeneration.invalidate();
          result = ResultFailure(_asFailure(error));
        } else {
          result = stale;
        }
      }
      if (!result.isSuccess) {
        // The reservation remains held: every newer sign-in is still waiting,
        // so rollback cannot delete a newer successfully persisted session.
        // Include stale writes that already landed, even if the next attempt
        // times out while waiting or subsequently fails at the server.
        try {
          await _clearSignInCache();
        } on Object catch (error) {
          result = ResultFailure(_asFailure(error));
        }
      }
      return result;
    } finally {
      done.complete();
      await persistence;
    }
  }

  Future<Result<User>> _writeSignIn(
    AuthResponseModel authResponse,
    int generation,
  ) async {
    const stale = ResultFailure<User>(_signInSessionEnded);
    // Replace the complete credential set after the remote request succeeds.
    // An absent refresh token must not inherit another session's token.
    await _clearSignInCache();
    if (!sessionGeneration.isCurrent(generation)) return stale;
    await localDataSource.cacheToken(authResponse.token);
    if (!sessionGeneration.isCurrent(generation)) return stale;
    final refreshToken = authResponse.refreshToken;
    if (refreshToken != null) {
      await localDataSource.cacheRefreshToken(refreshToken);
    }
    if (!sessionGeneration.isCurrent(generation)) return stale;
    // A user is restorable only after both credential writes succeeded.
    await localDataSource.cacheUser(authResponse.user);
    if (!sessionGeneration.isCurrent(generation)) return stale;
    return Success(authResponse.user);
  }

  Future<void> _clearSignInCache() async {
    try {
      await localDataSource.clearCache();
    } finally {
      // Local teardown has run (or been attempted), so a failed replacement
      // must not keep the previous user visible in memory.
      sessionSink?.onSessionTerminated();
    }
  }

  Future<Result<String>>? _pendingRefresh;
  int? _pendingRefreshGeneration;

  /// Exchanges the stored refresh token for a new credential pair.
  ///
  /// Both writes are conditional on the session still being the one this call
  /// started under: [logout], a forced logout or a fresh [login] can replace
  /// the credential set during the round trip, and an unconditional write
  /// would re-arm a signed-out device.
  ///
  /// A stale refresh reports failure rather than [Success]: it did not produce
  /// a token this session can use. It deliberately does not *clear* anything -
  /// the session that replaced this one may own what is in the store now.
  @override
  Future<Result<String>> refreshToken() {
    if (sessionGeneration.hasPendingPersistence) {
      // This caller selected a session while its pair was uncommitted. It
      // must not refresh a replacement session after waiting for that write.
      return Future.syncValue(
        const ResultFailure(
          UnknownFailure(
            'Sign-in persistence is in progress',
            code: AuthErrorCodes.sessionTerminated,
          ),
        ),
      );
    }
    final generation = sessionGeneration.current;
    final pending = _pendingRefresh;
    if (pending != null && _pendingRefreshGeneration == generation) {
      return pending;
    }

    // Both manual callers and the interceptor rotate the same credential.
    // Share the entire operation, including persistence, within one session.
    // A new session starts its own request; the old operation remains guarded
    // by the generation checks and cannot clear the newer operation's slot.
    late final Future<Result<String>> run;
    run = _refreshToken(generation).whenComplete(() {
      if (identical(_pendingRefresh, run)) {
        _pendingRefresh = null;
        _pendingRefreshGeneration = null;
      }
    });
    _pendingRefresh = run;
    _pendingRefreshGeneration = generation;
    return run;
  }

  Future<Result<String>> _refreshToken(int generation) async {
    // Captured before the round trip; checked immediately before each write.
    try {
      final refreshToken = await localDataSource.getRefreshToken();
      if (refreshToken == null) {
        // No credential to revive the session with, which is the same thing to
        // a caller as a rejected one: only a fresh sign-in gets back in.
        return const ResultFailure(
          UnknownFailure(
            'No refresh token available',
            code: AuthErrorCodes.refreshTokenExpired,
          ),
        );
      }

      final authResponse = await remoteDataSource.refreshToken(refreshToken);
      const stale = ResultFailure<String>(
        UnknownFailure(
          'Session ended while the token refresh was in flight',
          code: AuthErrorCodes.sessionTerminated,
        ),
      );
      // Each check sits directly before the write it guards, with no await
      // between, so a logout that starts after a check issues its clear after
      // that write. A single check before both writes would let a logout land
      // between them. This relies on the `ITokenStore` applying writes and
      // clears in the order they were issued: `SecureTokenStore` queues them
      // and repairs a late write; on web the plugin alone would not.
      if (!sessionGeneration.isCurrent(generation)) return stale;
      await localDataSource.cacheToken(authResponse.token);
      if (authResponse.refreshToken != null) {
        if (!sessionGeneration.isCurrent(generation)) return stale;
        await localDataSource.cacheRefreshToken(authResponse.refreshToken!);
      }
      if (!sessionGeneration.isCurrent(generation)) return stale;
      return Success(authResponse.token);
    } on AppException catch (e) {
      return ResultFailure(_mapRefreshFailure(e));
    } on Exception catch (e) {
      return ResultFailure(ExceptionToFailureMapper.map(e));
    } on Object catch (_) {
      return const ResultFailure(_unreadableRefreshResponse);
    }
  }

  /// HTTP statuses from the refresh endpoint that mean the refresh token is
  /// dead. See [_mapRefreshFailure].
  static const Set<int> _deadRefreshTokenStatuses = {400, 401, 403};

  /// Maps a failed refresh round trip, tagging the cases that mean the refresh
  /// token itself is dead with [AuthErrorCodes.refreshTokenExpired].
  ///
  /// Two exception shapes mean that. The first is an [AuthException], which a
  /// custom data source raises for exactly this reason. The second is a
  /// [ServerException] whose status is in [_deadRefreshTokenStatuses]: the
  /// server rejecting the very token it was handed.
  ///
  /// - **401** is what many REST backends send for a dead refresh token.
  /// - **400** is what an OAuth 2.0 server sends: RFC 6749 section 5.2 answers
  ///   a revoked or expired refresh token with `400 invalid_grant`.
  /// - **403** is what many servers send for a token they refuse.
  ///
  /// Everything else is transport trouble and must leave the session alone:
  /// a timeout, a connection error, any 5xx, and the two 4xx statuses that
  /// mean "try again later" rather than "never" - 408 Request Timeout and
  /// 429 Too Many Requests.
  ///
  /// A 2xx whose body does not parse
  /// ([DioExceptionMapper.unreadableResponseCode]) fails closed like one that
  /// parses into the wrong shape: it is [_unreadableRefreshResponse], which
  /// ends the session. An unreadable 400, 401 or 403 is still a rejection.
  ///
  /// The tag is set here, in the layer that knows what the round trip meant;
  /// a caller must not infer it from `failure.message`.
  Failure _mapRefreshFailure(AppException exception) {
    if (exception is ServerException &&
        exception.code == DioExceptionMapper.unreadableResponseCode &&
        exception.statusCode != null &&
        exception.statusCode! >= 200 &&
        exception.statusCode! < 300) {
      return _unreadableRefreshResponse;
    }
    final rejected =
        exception is AuthException ||
        (exception is ServerException &&
            _deadRefreshTokenStatuses.contains(exception.statusCode));
    if (!rejected) {
      return ExceptionToFailureMapper.map(exception);
    }
    // Built rather than copied: `Failure.copyWith` falls back to the existing
    // code (`code ?? this.code`) and so cannot replace one the server sent.
    return AuthFailure(
      exception.message,
      code: AuthErrorCodes.refreshTokenExpired,
    );
  }
}
