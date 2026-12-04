import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/offline/local_first_reads.dart';
import 'package:frantend/core/platform/secure_key_store.dart';
import 'package:frantend/core/storage/secure_storage.dart';
import 'package:frantend/core/utils/decimal_utils.dart';
import 'package:frantend/core/utils/image_urls.dart';

class _CountingStore implements SecureKeyStore {
  final values = <String, String>{};
  int reads = 0;

  @override
  Future<String?> read(String key) async {
    reads++;
    return values[key];
  }

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<void> deleteAll() async => values.clear();
}

void main() {
  group('ImageUrls', () {
    const upload =
        'https://res.cloudinary.com/demo/image/upload/v1796315725/pos-demo/pharmacy/_cover.jpg';

    test('lists ask Cloudinary for a small, auto-encoded copy', () {
      expect(
        ImageUrls.thumbnail(upload),
        'https://res.cloudinary.com/demo/image/upload/'
        'w_300,c_limit,q_auto,f_auto/v1796315725/pos-demo/pharmacy/_cover.jpg',
      );
      expect(ImageUrls.cover(upload), contains('/upload/w_720,c_limit,'));
      expect(ImageUrls.detail(upload), contains('/upload/w_1080,c_limit,'));
    });

    test('an upload without a version is sized too', () {
      expect(
        ImageUrls.thumbnail(
          'https://res.cloudinary.com/demo/image/upload/pos-demo/a.jpg',
        ),
        'https://res.cloudinary.com/demo/image/upload/'
        'w_300,c_limit,q_auto,f_auto/pos-demo/a.jpg',
      );
    });

    test('an already transformed URL is left alone', () {
      const sized =
          'https://res.cloudinary.com/demo/image/upload/w_500,c_fill/v1/a.jpg';
      expect(ImageUrls.thumbnail(sized), sized);
    });

    test('other hosts and empty values are unchanged', () {
      const other = 'https://example.com/image/upload/a.jpg';
      expect(ImageUrls.thumbnail(other), other);
      expect(ImageUrls.thumbnail(null), isNull);
      expect(ImageUrls.thumbnail(''), '');
    });
  });

  group('DecimalUtils.plainQty', () {
    test('drops the trailing zeros of a quantity', () {
      expect(DecimalUtils.plainQty('1.0000'), '1');
      expect(DecimalUtils.plainQty('2.5000'), '2.5');
      expect(DecimalUtils.plainQty('0.0010'), '0.001');
      expect(DecimalUtils.plainQty('12'), '12');
    });

    test('keeps text that is not a number', () {
      expect(DecimalUtils.plainQty(null), '');
      expect(DecimalUtils.plainQty('n/a'), 'n/a');
    });
  });

  group('SecureStorage session cache', () {
    test('the token and tenant are read from the key store once', () async {
      final keys = _CountingStore()
        ..values['access_token'] = 'a1'
        ..values['tenant_id'] = 't1';
      final storage = SecureStorage(keys);

      for (var i = 0; i < 50; i++) {
        expect(await storage.getAccessToken(), 'a1');
        expect(await storage.getTenantId(), 't1');
      }
      expect(keys.reads, 2);
    });

    test('writes and sign-out keep the copy current', () async {
      final keys = _CountingStore();
      final storage = SecureStorage(keys);
      expect(await storage.getAccessToken(), isNull);

      await storage.saveTokens(accessToken: 'a2', refreshToken: 'r2');
      expect(await storage.getAccessToken(), 'a2');
      expect(await storage.getRefreshToken(), 'r2');

      await storage.clearAuthSession();
      expect(await storage.getAccessToken(), isNull);
      expect(keys.values.containsKey('access_token'), isFalse);

      await storage.saveTenantId('t9');
      await storage.clearAll();
      expect(await storage.getTenantId(), isNull);
      expect(keys.values, isEmpty);
    });

    test('the business name is kept per business', () async {
      final storage = SecureStorage(_CountingStore());
      await storage.saveBusinessName('b1', 'Sehat Pharmacy Demo');
      expect(await storage.getBusinessName('b1'), 'Sehat Pharmacy Demo');
      expect(await storage.getBusinessName('b2'), isNull);
    });

    test('the business name is read from the key store once', () async {
      final keys = _CountingStore()..values['business_name_b1'] = 'Sehat';
      final storage = SecureStorage(keys);
      for (var i = 0; i < 20; i++) {
        expect(await storage.getBusinessName('b1'), 'Sehat');
      }
      expect(keys.reads, 1);

      await storage.clearAll();
      expect(await storage.getBusinessName('b1'), isNull);
    });
  });

  group('LocalFirstReads.coversSalesFrom', () {
    final now = DateTime(2026, 12, 4, 15);

    test('the last week and month are on the device', () {
      expect(
        LocalFirstReads.coversSalesFrom(DateTime(2026, 11, 28), now: now),
        isTrue,
      );
      expect(
        LocalFirstReads.coversSalesFrom(DateTime(2026, 11, 6), now: now),
        isTrue,
      );
    });

    test('older ranges and open ranges go to the server', () {
      expect(
        LocalFirstReads.coversSalesFrom(DateTime(2026, 10, 1), now: now),
        isFalse,
      );
      expect(LocalFirstReads.coversSalesFrom(null, now: now), isFalse);
    });
  });
}
