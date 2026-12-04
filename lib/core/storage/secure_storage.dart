import 'package:frantend/core/platform/secure_key_store.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class SecureStorage {
  SecureStorage([SecureKeyStore? store])
      : _storage = store ?? const FlutterSecureKeyStore();

  final SecureKeyStore _storage;

  /// Session values kept in memory after the first read. Every request reads
  /// the token and the tenant; on Android each key-store read is a platform
  /// call that runs one after the other, so without this a burst of requests
  /// queued behind hundreds of reads (seconds on a slow phone). All writes of
  /// these keys go through this class, which keeps the copy current.
  final Map<String, String?> _session = {};
  static const _sessionKeys = {
    _accessTokenKey,
    _refreshTokenKey,
    _tenantIdKey,
    _userIdKey,
    _isDemoKey,
  };

  Future<String?> _read(String key) async {
    if (_session.containsKey(key)) return _session[key];
    final value = await _storage.read(key);
    if (_sessionKeys.contains(key)) _session[key] = value;
    return value;
  }

  Future<void> _write(String key, String value) async {
    _session.remove(key);
    await _storage.write(key, value);
    if (_sessionKeys.contains(key)) _session[key] = value;
  }

  Future<void> _delete(String key) async {
    _session.remove(key);
    await _storage.delete(key);
    if (_sessionKeys.contains(key)) _session[key] = null;
  }

  static const String _accessTokenKey = 'access_token';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _tenantIdKey = 'tenant_id';
  static const String _userIdKey = 'user_id';
  static const String _pinDeviceCacheKey = 'pin_device_cache';
  static const String _isDemoKey = 'is_demo_session';

  Future<String?> getAccessToken() => _read(_accessTokenKey);

  Future<String?> getRefreshToken() => _read(_refreshTokenKey);

  Future<String?> getTenantId() => _read(_tenantIdKey);

  Future<String?> getUserId() => _read(_userIdKey);

  Future<bool> getIsDemo() async => (await _read(_isDemoKey)) == 'true';

  Future<void> saveIsDemo(bool value) =>
      value ? _write(_isDemoKey, 'true') : _delete(_isDemoKey);

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _write(_accessTokenKey, accessToken);
    await _write(_refreshTokenKey, refreshToken);
  }

  Future<void> saveTenantId(String tenantId) => _write(_tenantIdKey, tenantId);

  Future<void> saveUserId(String userId) => _write(_userIdKey, userId);

  Future<void> clearAll() async {
    _session.clear();
    _businessNames.clear();
    await _storage.deleteAll();
    for (final key in _sessionKeys) {
      _session[key] = null;
    }
  }

  Future<void> clearPinDeviceCache() => _storage.delete(_pinDeviceCacheKey);

  /// Clears auth session keys only; preserves PIN device cache.
  Future<void> clearAuthSession() async {
    await _delete(_accessTokenKey);
    await _delete(_refreshTokenKey);
    await _delete(_tenantIdKey);
    await _delete(_userIdKey);
    await _delete(_isDemoKey);
  }

  /// The business's display name ("Sehat Pharmacy Demo"), kept with the
  /// session so the top bar names the shop from the first frame.
  static String _businessNameKey(String businessId) =>
      'business_name_$businessId';

  /// Read on every local query (with the cached user): kept in memory after
  /// the first read.
  final _businessNames = <String, String?>{};

  Future<String?> getBusinessName(String businessId) async {
    if (_businessNames.containsKey(businessId)) {
      return _businessNames[businessId];
    }
    final name = await _storage.read(_businessNameKey(businessId));
    return _businessNames[businessId] = name;
  }

  Future<void> saveBusinessName(String businessId, String name) async {
    _businessNames.remove(businessId);
    await _storage.write(_businessNameKey(businessId), name);
    _businessNames[businessId] = name;
  }

  Future<String?> getPinDeviceCache() => _storage.read(_pinDeviceCacheKey);

  Future<void> savePinDeviceCache(String json) =>
      _storage.write(_pinDeviceCacheKey, json);

  static String _hasPinKey(String userId) => 'has_pin_$userId';

  Future<bool> getUserHasPin(String userId) async {
    final val = await _storage.read(_hasPinKey(userId));
    return val == 'true';
  }

  Future<void> setUserHasPin(String userId, bool hasPin) =>
      hasPin ? _storage.write(_hasPinKey(userId), 'true') : _storage.delete(_hasPinKey(userId));

  Future<bool> hasValidSession() async {
    final token = await getAccessToken();
    return token != null && token.isNotEmpty;
  }
}
