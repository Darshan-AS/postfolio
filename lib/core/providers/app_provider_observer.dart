import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart'
    show ProviderDisposedException, ProviderException;

/// Disables Riverpod 3's default 10-attempt background retry loop so intentional
/// repository/offline failures surface immediately to Postfolio's explicit Retry UI.
///
/// Providers requiring bounded retries (such as `isAdmin` for transient `PGRST303`
/// JWT clock-skew on sign-in) implement retry explicitly.
Duration? postfolioProviderRetry(int retryCount, Object error) => null;

/// Forwards unexpected runtime [Error]s thrown inside Riverpod providers to the
/// app's crash/error reporter while ignoring expected user-facing [Exception]s
/// (already mapped by `SupabaseErrorMapper` / surfaced via UI) and disposal races.
final class AppProviderObserver extends ProviderObserver {
  const AppProviderObserver({required this.onUnexpectedError});

  final void Function(Object error, StackTrace stackTrace) onUnexpectedError;

  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    if (error is ProviderException || error is ProviderDisposedException) {
      return;
    }
    // Repository/controller failures throw `Exception` (or `RDLedgerException`)
    // intentionally for UI error states, and `SupabaseErrorMapper` already reports
    // unexpected backend failures. Forward only unmapped Dart `Error`s here.
    if (error is! Error) return;
    onUnexpectedError(error, stackTrace);
  }
}
