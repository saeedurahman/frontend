import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

/// One server answer for small reads that several parts of the app ask for
/// at the same moment. Right after sign-in or app start the tax settings,
/// the currency label, the POS, the receipt cache, the business session and
/// the branch selector all read `/settings`, `/business/me` or `/branches`.
///
/// - While a read is on its way, the same read (same path, query and
///   session) shares it instead of sending a second request.
/// - Its answer is reused for [maxAge]: long enough to cover that burst, too
///   short to show anything stale.
/// - Any write sent through the client ([forget], called for every POST,
///   PUT, PATCH and DELETE) drops every stored answer, so a screen that
///   changes a setting reads the new value straight away.
/// - Each caller gets its own copy of the data.
class SharedReads {
  SharedReads(
    this._dio, {
    required Future<String> Function() session,
    this.maxAge = const Duration(seconds: 10),
    DateTime Function()? clock,
  })  : _session = session,
        _clock = clock ?? DateTime.now;

  /// Sends every read straight through, shares and keeps nothing: for test
  /// doubles of the HTTP client.
  SharedReads.direct(Dio dio)
      : this(dio, session: () async => '', maxAge: Duration.zero);

  final Dio _dio;
  final Future<String> Function() _session;
  final Duration maxAge;
  final DateTime Function() _clock;

  final _inFlight = <String, Future<Response<dynamic>>>{};
  final _answers = <String, ({DateTime at, Response<dynamic> response})>{};

  /// Bumped by [forget]: a read that started before a write is not stored.
  int _generation = 0;

  /// Reads answered without a request of their own (tests, timings).
  int shared = 0;

  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final query = (queryParameters?.entries.toList() ?? [])
      ..sort((a, b) => a.key.compareTo(b.key));
    final key = [
      path,
      for (final e in query) '${e.key}=${e.value}',
      await _session(),
    ].join('|');

    final stored = _answers[key];
    if (stored != null && _clock().difference(stored.at) < maxAge) {
      shared++;
      return _copy(stored.response);
    }

    final pending = _inFlight[key];
    if (pending != null) {
      shared++;
      return _copy(await pending);
    }

    final generation = _generation;
    final request = _dio.get<dynamic>(
      path,
      queryParameters: queryParameters,
      options: options,
    );
    _inFlight[key] = request;
    try {
      final response = await request;
      if (generation == _generation) {
        _answers[key] = (at: _clock(), response: response);
      }
      return _copy(response);
    } finally {
      if (identical(_inFlight[key], request)) _inFlight.remove(key);
    }
  }

  /// Something was written: the next read goes to the server.
  void forget() {
    _generation++;
    _answers.clear();
    _inFlight.clear();
  }

  static Response<dynamic> _copy(Response<dynamic> source) => Response<dynamic>(
        requestOptions: source.requestOptions,
        data: source.data is Map || source.data is List
            ? jsonDecode(jsonEncode(source.data))
            : source.data,
        statusCode: source.statusCode,
        statusMessage: source.statusMessage,
        headers: source.headers,
        extra: source.extra,
      );
}
