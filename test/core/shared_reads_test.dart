import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/network/shared_reads.dart';

import '../helpers/fake_http.dart';

void main() {
  late Dio dio;
  late FakeAdapter adapter;
  late SharedReads reads;
  var session = 't1:a1';
  var now = DateTime(2026, 12, 4, 10);
  Completer<void>? gate;
  var fail = false;

  setUp(() {
    session = 't1:a1';
    now = DateTime(2026, 12, 4, 10);
    gate = null;
    fail = false;
    adapter = FakeAdapter((o) async {
      await gate?.future;
      if (fail) return jsonResponse({'detail': 'boom'}, status: 500);
      return jsonResponse([
        {'key': 'currency', 'value': 'PKR', 'n': adapter.requests.length},
      ]);
    });
    dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
      ..httpClientAdapter = adapter;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (o, h) {
          if (o.method != 'GET') reads.forget();
          h.next(o);
        },
      ),
    );
    reads = SharedReads(
      dio,
      session: () async => session,
      clock: () => now,
    );
  });

  int gets(String path) => adapter.requests
      .where((r) => r.method == 'GET' && r.path == path)
      .length;

  test('a burst of the same read sends one request', () async {
    gate = Completer<void>();
    final burst = [for (var i = 0; i < 7; i++) reads.get('/settings')];
    gate!.complete();
    final answers = await Future.wait(burst);

    expect(gets('/settings'), 1);
    expect(reads.shared, 6);
    expect(answers.map((r) => (r.data as List).first['value']).toSet(), {'PKR'});
  });

  test('a read just after is answered from the same reply; later it is not',
      () async {
    await reads.get('/settings');
    now = now.add(const Duration(seconds: 3));
    await reads.get('/settings');
    expect(gets('/settings'), 1);

    now = now.add(const Duration(seconds: 10));
    await reads.get('/settings');
    expect(gets('/settings'), 2);
  });

  test('each caller gets its own copy', () async {
    final first = await reads.get('/settings');
    (first.data as List).first['value'] = 'changed';
    final second = await reads.get('/settings');
    expect((second.data as List).first['value'], 'PKR');
  });

  test('a write makes the next read go to the server', () async {
    await reads.get('/settings');
    await dio.put<dynamic>('/settings', data: {'key': 'currency'});
    await reads.get('/settings');
    expect(gets('/settings'), 2);
  });

  test('a read that started before a write is not kept', () async {
    gate = Completer<void>();
    final early = reads.get('/settings');
    await Future<void>.delayed(Duration.zero);
    reads.forget();
    gate!.complete();
    await early;
    await reads.get('/settings');
    expect(gets('/settings'), 2);
  });

  test('query and session are part of the key', () async {
    await reads.get('/settings');
    await reads.get('/settings', queryParameters: {'branch_id': 'b1'});
    session = 't2:a9';
    await reads.get('/settings');
    expect(gets('/settings'), 3);
  });

  test('a failure reaches every waiting caller and is not kept', () async {
    fail = true;
    gate = Completer<void>();
    final a = reads.get('/branches');
    final b = reads.get('/branches');
    gate!.complete();
    await expectLater(a, throwsA(isA<DioException>()));
    await expectLater(b, throwsA(isA<DioException>()));
    expect(gets('/branches'), 1);

    fail = false;
    final ok = await reads.get('/branches');
    expect(ok.statusCode, 200);
    expect(gets('/branches'), 2);
  });
}
