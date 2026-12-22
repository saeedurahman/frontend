import 'dart:io' show HttpDate;

import 'package:dio/dio.dart';
import 'package:frantend/core/error/api_error_parser.dart';
import 'package:frantend/core/error/exceptions.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/error/user_error_message.dart';
import 'package:frantend/core/network/interceptors/auth_interceptor.dart';
import 'package:frantend/core/utils/json_num.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class ErrorHandler {
  const ErrorHandler();

  Failure mapExceptionToFailure(Object error) {
    if (error is Failure) return error;

    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.connectionError:
          // The library's own text is for logs; the screen gets plain words.
          return const NetworkFailure(UserErrorMessage.offline);
        case DioExceptionType.badResponse:
          // A 401 anywhere but sign-in means this session is over.
          if (error.response?.statusCode == 401 &&
              _isSessionAnswer(error.requestOptions, error.response?.data)) {
            return const AuthFailure(UserErrorMessage.sessionExpired);
          }
          return mapStatus(
            error.response?.statusCode,
            error.response?.data,
            headers: error.response?.headers,
          );
        default:
          if (UserErrorMessage.isConnectionError(error)) {
            return const NetworkFailure(UserErrorMessage.offline);
          }
          return ServerFailure(
            UserErrorMessage.clean(error.message, fallback: 'Request failed'),
          );
      }
    }

    if (UserErrorMessage.isConnectionError(error)) {
      return const NetworkFailure(UserErrorMessage.offline);
    }

    if (error is AuthException) return AuthFailure(error.message);
    if (error is NetworkException) {
      return NetworkFailure(
        UserErrorMessage.clean(error.message, fallback: UserErrorMessage.offline),
      );
    }
    if (error is CacheException) return CacheFailure(error.message);
    if (error is ServerException) return ServerFailure(error.message);
    if (error is ValidationException) return ValidationFailure(error.message);
    if (error is SyncException) return SyncFailure(error.message);
    if (error is ResponseParseException) return ServerFailure(error.userMessage);

    return UnknownFailure(UserErrorMessage.from(error));
  }

  /// False for a refused password or PIN, which keeps the server's words.
  static bool _isSessionAnswer(RequestOptions request, dynamic data) =>
      !AuthInterceptor.isAuthExchangePath(request.path) &&
      !RegExp('credential|password|pin\\b', caseSensitive: false)
          .hasMatch(ApiErrorParser.message(data, fallback: ''));

  /// The server's refusal in words: permission keys and feature flag names
  /// mean nothing to a shopkeeper.
  static String _forbidden(String message) {
    if (message.isEmpty ||
        message.startsWith('Permission required:') ||
        message.startsWith('One of these permissions required:')) {
      return UserErrorMessage.accessDenied;
    }
    if (message.startsWith('Feature not enabled:')) {
      return UserErrorMessage.featureOff;
    }
    return message;
  }

  /// Maps an HTTP status + body to a typed [Failure].
  Failure mapStatus(int? statusCode, dynamic data, {Headers? headers}) {
    final message = ApiErrorParser.message(data);
    switch (statusCode) {
      case 401:
        return AuthFailure(message);
      case 402:
        return SubscriptionFailure.fromBody(data);
      case 403:
        final code = ApiErrorParser.code(data);
        if (code == 'demo_read_only') {
          return const PermissionDeniedFailure(
            'This is a demo, this action is disabled',
            'demo_read_only',
          );
        }
        return PermissionDeniedFailure(
          _forbidden(ApiErrorParser.message(data, fallback: '')),
          code,
        );
      case 404:
        return NotFoundFailure(
          data is Map && (data['detail'] is String || data['detail'] is Map)
              ? message
              : 'Not found',
          ApiErrorParser.code(data),
        );
      case 409:
        return ConflictFailure(message, ApiErrorParser.code(data));
      case 422:
        final fields = data is Map
            ? ApiErrorParser.fieldErrors(data['detail'])
            : const <String, String>{};
        return ValidationFailure(message, fields, ApiErrorParser.code(data));
      case 429:
        return RateLimitFailure(
          retryAfterSeconds: parseRetryAfter(headers?.value('retry-after')),
        );
      default:
        final code = ApiErrorParser.code(data);
        // A broken server's own text is not for the screen; a coded answer is.
        return ServerFailure(
          statusCode != null && statusCode >= 500 && code == null
              ? UserErrorMessage.serverProblem
              : message,
          code,
          ApiErrorParser.creditNumbers(data),
        );
    }
  }

  /// `Retry-After` is either delta-seconds or an HTTP date.
  static int parseRetryAfter(String? value, {DateTime? now}) {
    if (value == null || value.trim().isEmpty) return 60;
    final seconds = int.tryParse(value.trim());
    if (seconds != null) return seconds < 1 ? 1 : seconds;
    try {
      final date = _parseHttpDate(value.trim());
      final delta = date.difference(now ?? DateTime.now().toUtc()).inSeconds;
      return delta < 1 ? 1 : delta;
    } catch (_) {
      return 60;
    }
  }

  static DateTime _parseHttpDate(String value) {
    // e.g. "Wed, 21 Oct 2026 07:28:00 GMT"
    return HttpDate.parse(value);
  }
}
