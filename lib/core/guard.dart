import 'exceptions.dart';
import 'failure.dart';
import 'result.dart';

/// Runs a remote call and converts the service-layer exceptions into a typed
/// [Failure], so every Phase 2 repository handles errors the same way.
Future<Result<T>> guardRemote<T>(
  Future<T> Function() body, {
  required String what,
}) async {
  try {
    return Success(await body());
  } on NoConnectionException catch (e) {
    return ResultFailure(NetworkFailure(e.message));
  } on ApiException catch (e) {
    return ResultFailure(
      ApiFailure('Could not $what: ${e.message}', statusCode: e.statusCode),
    );
  } on ParseException {
    return ResultFailure(
      ApiFailure('Unexpected response while trying to $what.'),
    );
  } catch (e) {
    return ResultFailure(UnexpectedFailure('Could not $what: $e'));
  }
}
