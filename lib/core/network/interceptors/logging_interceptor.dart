import 'package:dio/dio.dart';
import 'package:frantend/core/sync/sync_timings.dart';
import 'package:frantend/core/utils/logger.dart';

class LoggingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    AppLogger.debug(
      'REQUEST [${options.method}] ${options.uri}',
    );
    if (SyncTimings.enabled) {
      options.extra['timing_start'] = DateTime.now().millisecondsSinceEpoch;
      SyncTimings.mark('http > ${options.method} ${options.path}');
    }
    handler.next(options);
  }

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    AppLogger.debug(
      'RESPONSE [${response.statusCode}] ${response.requestOptions.uri}',
    );
    _trace(response.requestOptions, '${response.statusCode}');
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    AppLogger.error(
      'ERROR [${err.response?.statusCode}] ${err.requestOptions.uri}: ${err.message}',
    );
    _trace(err.requestOptions, 'error ${err.response?.statusCode ?? err.type.name}');
    handler.next(err);
  }

  static void _trace(RequestOptions options, String result) {
    if (!SyncTimings.enabled) return;
    final start = options.extra['timing_start'];
    final ms = start is int ? DateTime.now().millisecondsSinceEpoch - start : -1;
    SyncTimings.mark('http < ${options.method} ${options.path} $result ${ms}ms');
  }
}
