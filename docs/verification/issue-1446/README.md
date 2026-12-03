# Issue 1446 - unreadable body and failed refresh reported by their cause

Merged as PR 1449, squash commit ea6076478d5 on main. Verified on that commit with Flutter 3.50.1.

Baseline (before the fix, f079683103e): `baseline-probe.log`, with its source in `baseline-probe.dart.txt`. A 200 response typed `application/json` with body `<html>Bad Gateway</html>` maps to `NetworkException(UNKNOWN_NETWORK_ERROR)`, then to `NetworkFailure`.

| Criterion | Artifact |
|---|---|
| 1. An unparseable JSON body maps to an unreadable-response code, not `UNKNOWN_NETWORK_ERROR`; a unit test pins it | `focused-tests.log`: `a JSON-typed 200 / 503 body that does not parse is an unreadable response, not a lost connection` (`unreadable_body_transformer_test`) and `passes the unreadable-body ServerException through` (mapper). Decoding is detected in `UnreadableBodyTransformer` rather than the mapper, after the pre-merge review. A bare `FormatException` raised before sending stays `UNKNOWN_NETWORK_ERROR`: see `does not blame the server for a bare FormatException` and `an invalid header value ... is not blamed on the server` |
| 2. Login with a non-JSON 200 body shows the unreadable-response message, not no-connection | `focused-tests.log`: `HTTP login malformed JSON fails without storing credentials` (`ServerFailure`/`UNREADABLE_RESPONSE`, `localizedMessage` is not `failureNoConnection`); `every code DioExceptionMapper and AuthRepositoryImpl emit has its own mapping` |
| 3 (amended). A non-JSON refresh body fails the request as unreadable and keeps the session, as a 5xx does | `focused-tests.log`: `HTTP refresh whose JSON body does not parse keeps the session and fails the request as unreadable, not offline`. The carried refresh cause: `criterion 1/2: a RECEIVE_TIMEOUT / a 503 leaves tokens, ... intact` (type, code and message kept). **Correction:** the amendment assumed the status is unknown. The G3 security review showed that `transformResponse` can read it, so a 400/401/403 rejection with an unreadable body wrongly keeps the session. That is tracked as #1450 (P1). |
| 4. Socket, timeout and TLS keep their codes; the error and auth suites pass | `tests.log` (full suite: 5081 passed, 14 skipped, exit 0); `analyze.log`; `format.log` |

Also covered: `HTTP replay after a refresh reports a non-JSON body as unreadable`. That case fails without the replay client's transformer line (pre-merge review 2).

No PNG was produced (`--no-goldens`); the change is not visual.
