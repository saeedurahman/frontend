import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/error/user_error_message.dart';

/// Structured error representation for mobile banners, inline states, and dialogs.
class AppErrorPresentation {
  const AppErrorPresentation({
    required this.title,
    required this.message,
    this.actionLabel = 'Try again',
    this.isOffline = false,
    this.isAuthError = false,
    this.isPermissionError = false,
    this.isSubscriptionError = false,
    this.isRateLimited = false,
    this.retryAfterSeconds,
  });

  final String title;
  final String message;
  final String actionLabel;
  final bool isOffline;
  final bool isAuthError;
  final bool isPermissionError;
  final bool isSubscriptionError;
  final bool isRateLimited;
  final int? retryAfterSeconds;
}

/// Maps any [Failure] or thrown exception into calm, non-technical mobile UI copy.
abstract final class AppErrorMapper {
  static AppErrorPresentation map(
    Object? error, {
    String fallback = UserErrorMessage.generic,
  }) {
    if (error is UnconfirmedPaymentFailure) {
      return AppErrorPresentation(
        title: 'Payment not confirmed',
        message: UserErrorMessage.clean(error.message, fallback: fallback),
        actionLabel: 'Check ledger',
        isOffline: true,
      );
    }

    if (error is NetworkFailure || UserErrorMessage.isConnectionError(error)) {
      return AppErrorPresentation(
        title: 'No internet connection',
        message: error is Failure
            ? UserErrorMessage.clean(
                error.message,
                fallback: UserErrorMessage.offline,
              )
            : UserErrorMessage.offline,
        actionLabel: 'Retry',
        isOffline: true,
      );
    }

    if (error is RateLimitFailure) {
      return AppErrorPresentation(
        title: 'Too many attempts',
        message: error.message,
        actionLabel: 'Wait ${error.retryAfterSeconds}s',
        isRateLimited: true,
        retryAfterSeconds: error.retryAfterSeconds,
      );
    }

    if (error is AuthFailure) {
      return AppErrorPresentation(
        title: 'Sign-in issue',
        message: UserErrorMessage.clean(
          error.message,
          fallback: 'Please check your credentials and sign in again.',
        ),
        actionLabel: 'Sign in',
        isAuthError: true,
      );
    }

    if (error is PermissionDeniedFailure) {
      if (error.code == 'demo_read_only') {
        return const AppErrorPresentation(
          title: 'Demo mode',
          message: 'This is a demo, this action is disabled',
          actionLabel: 'OK',
          isPermissionError: true,
        );
      }
      return AppErrorPresentation(
        title: 'No access',
        message: UserErrorMessage.clean(
          error.message,
          fallback: "You don't have permission for this action.",
        ),
        actionLabel: 'Go to Home',
        isPermissionError: true,
      );
    }

    if (error is SubscriptionFailure) {
      return AppErrorPresentation(
        title: error.isGraceReadOnly
            ? 'Read-only mode'
            : 'Subscription needs renewal',
        message: UserErrorMessage.clean(error.message),
        actionLabel: 'Renew plan',
        isSubscriptionError: true,
      );
    }

    if (error is PendingWorkFailure) {
      return AppErrorPresentation(
        title: 'Changes waiting to upload',
        message: error.message,
        actionLabel: 'Open Sync Center',
      );
    }

    if (error is SyncFailure) {
      return AppErrorPresentation(
        title: 'Sync problem',
        message: UserErrorMessage.clean(error.message, fallback: fallback),
        actionLabel: 'Open Sync Center',
      );
    }

    if (error is ValidationFailure) {
      final firstField = error.fieldErrors.values
          .map((e) => e.trim())
          .firstWhere((e) => e.isNotEmpty, orElse: () => '');
      return AppErrorPresentation(
        title: 'Check your entry',
        message: firstField.isNotEmpty
            ? UserErrorMessage.clean(firstField, fallback: error.message)
            : UserErrorMessage.clean(error.message, fallback: fallback),
        actionLabel: 'Review',
      );
    }

    if (error is ConflictFailure) {
      return AppErrorPresentation(
        // A coded conflict says what clashes; a bare one is a duplicate.
        title: error.code == null ? 'Already exists' : 'Not possible right now',
        message: UserErrorMessage.clean(error.message, fallback: fallback),
        actionLabel: 'Refresh',
      );
    }

    if (error is NotFoundFailure) {
      return AppErrorPresentation(
        title: 'Not found',
        message: UserErrorMessage.clean(error.message, fallback: fallback),
        actionLabel: 'Refresh',
      );
    }

    if (error is CacheFailure) {
      return AppErrorPresentation(
        title: 'Local storage issue',
        message: UserErrorMessage.clean(error.message, fallback: fallback),
        actionLabel: 'Retry',
      );
    }

    return AppErrorPresentation(
      title: 'Something went wrong',
      message: UserErrorMessage.from(error, fallback: fallback),
      actionLabel: 'Try again',
    );
  }
}
