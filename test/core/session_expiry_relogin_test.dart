// A session that expires and a fresh sign-in must recover without an app
// restart. The case seen on the phone: the demo business is rebuilt daily, so
// the old refresh token is refused and the new demo has new branch ids.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frantend/core/connectivity/connectivity_probe.dart';
import 'package:frantend/core/database/app_database.dart';
import 'package:frantend/core/di/injection.dart';
import 'package:frantend/core/error/error_handler.dart';
import 'package:frantend/core/identity/device_identity.dart';
import 'package:frantend/core/identity/id_generator.dart';
import 'package:frantend/core/lifecycle/local_data_lifecycle.dart';
import 'package:frantend/core/network/dio_client.dart';
import 'package:frantend/core/platform/secure_key_store.dart';
import 'package:frantend/core/router/route_guards.dart';
import 'package:frantend/core/session/session_services.dart';
import 'package:frantend/core/storage/secure_storage.dart';
import 'package:frantend/features/auth/data/datasources/auth_local_datasource.dart';
import 'package:frantend/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:frantend/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:frantend/features/auth/domain/offline/credential_hasher.dart';
import 'package:frantend/features/auth/domain/offline/offline_credential_verifier.dart';
import 'package:frantend/features/auth/domain/usecases/seed_pin_device_cache_usecase.dart';
import 'package:frantend/features/branches/data/datasources/branches_remote_datasource.dart';
import 'package:frantend/features/branches/data/repositories/branches_repository_impl.dart';
import 'package:frantend/features/branches/domain/usecases/branches_usecases.dart';
import 'package:frantend/features/branches/presentation/cubit/branch_selector_cubit.dart';
import 'package:frantend/features/dashboard/data/datasources/dashboard_remote_datasource.dart';
import 'package:frantend/features/restaurant/domain/usecases/load_business_session_usecase.dart';

import '../helpers/fake_http.dart';

/// One demo business at a time. [reset] deletes it and builds the next one:
/// new ids, and every old token refused.
class _DemoServer {
  int generation = 1;

  String get business => 'biz-$generation';
  String get branch => 'branch-$generation';
  String get access => 'access-$generation';
  String get refresh => 'refresh-$generation';

  void reset() => generation++;

  Map<String, dynamic> get _user => {
    'id': 'user-$generation',
    'name': 'Demo Manager',
    'role': 'owner',
    'roles': ['Owner'],
    'business_id': business,
    'business_slug': 'demo-pharmacy',
    'branch_id': branch,
    'permission_keys': ['branches.view', 'reports.view'],
  };

  FakeAdapter get adapter => FakeAdapter((request) {
    final path = request.path;
    if (path.endsWith('/auth/demo')) {
      return jsonResponse({
        'access_token': access,
        'refresh_token': refresh,
        'token_type': 'bearer',
        'user': _user,
      });
    }
    if (path.endsWith('/auth/refresh')) {
      final body = request.data is String
          ? jsonDecode(request.data as String) as Map
          : request.data as Map;
      return body['refresh_token'] == refresh
          ? jsonResponse({'access_token': access, 'refresh_token': refresh})
          : jsonResponse({'detail': 'Invalid refresh token'}, status: 401);
    }
    if (request.headers['Authorization'] != 'Bearer $access') {
      return jsonResponse({'detail': 'Token is no longer valid'}, status: 401);
    }
    final asked = request.queryParameters['branch_id'];
    if (asked != null && asked != branch) {
      return jsonResponse({
        'detail': 'You do not have access to this branch',
      }, status: 403);
    }
    if (path.endsWith('/branches')) {
      return jsonResponse([
        {
          'id': branch,
          'business_id': business,
          'name': 'Gulberg Branch',
          'is_default': true,
        },
      ]);
    }
    return jsonResponse(<String, dynamic>{});
  });
}

class _Seed extends Fake implements SeedPinDeviceCacheUseCase {
  @override
  Future<void> call(user) async {}
}

class _Session extends Fake implements LoadBusinessSessionUseCase {
  @override
  Future<void> call() async {}

  @override
  void reset() {}
}

void main() {
  late _DemoServer server;
  late AppDatabase db;
  late AuthGuard guard;
  late DioClient client;
  late AuthRepositoryImpl auth;
  late BranchSelectorCubit branches;
  late DashboardRemoteDataSourceImpl dashboard;

  setUp(() async {
    await sl.reset();
    server = _DemoServer();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final keys = InMemorySecureKeyStore();
    final storage = SecureStorage(keys);
    guard = AuthGuard(storage);
    sl.registerSingleton<AuthGuard>(guard);
    sl.registerSingleton<DeviceIdentity>(
      DeviceIdentity(store: keys, ids: UuidIdGenerator(), hostName: () => 't'),
    );
    client = DioClient(secureStorage: storage);
    client.dio.httpClientAdapter = server.adapter;

    final local = AuthLocalDataSourceImpl(storage, db);
    auth = AuthRepositoryImpl(
      remoteDataSource: AuthRemoteDataSourceImpl(client.dio),
      localDataSource: local,
      connectivityProbe: FixedConnectivityProbe(ReachabilityStatus.online),
      errorHandler: const ErrorHandler(),
      seedPinDeviceCache: _Seed(),
      loadBusinessSession: _Session(),
      offlineCredentials: OfflineCredentialVerifier(
        store: keys,
        hasher: Pbkdf2CredentialHasher(iterations: 100),
      ),
      localDataLifecycle: LocalDataLifecycle(
        database: db,
        offlineCredentials: OfflineCredentialVerifier(
          store: keys,
          hasher: Pbkdf2CredentialHasher(iterations: 100),
        ),
        secureStore: keys,
      ),
    );
    branches = BranchSelectorCubit(
      BranchesUseCases(
        BranchesRepositoryImpl(
          remoteDataSource: BranchesRemoteDataSource(client),
          errorHandler: const ErrorHandler(),
        ),
      ),
      local,
    );
    dashboard = DashboardRemoteDataSourceImpl(client);
    SessionServices.forgetOnSignOut(guard, branches: branches);
  });

  tearDown(() async {
    await branches.close();
    await db.close();
    await sl.reset();
  });

  Future<void> signInToDemo() async {
    final result = await auth.startDemo('pharmacy');
    expect(result.isRight(), isTrue, reason: '$result');
    guard.setAuthenticated(true);
    await branches.startSession();
  }

  Future<void> readDashboard() =>
      dashboard.getSummary(branchId: branches.state.selectedBranchId);

  test('expired session then sign-in again: reads recover, no restart', () async {
    await signInToDemo();
    expect(branches.state.selectedBranchId, 'branch-1');
    await readDashboard();

    // Data of the first business on the device.
    await db.into(db.masterDataCacheTable).insert(
      MasterDataCacheTableCompanion.insert(
        cacheKey: 'sales',
        jsonData: '{}',
        cachedAt: DateTime(2026, 12, 8),
      ),
    );

    server.reset();
    await expectLater(readDashboard(), throwsA(anything));
    expect(guard.isAuthenticated, isFalse, reason: 'the refresh was refused');
    expect(
      branches.state.selectedBranchId,
      isNull,
      reason: 'a branch of the dead session must not be remembered',
    );

    // Signed in again: the screens may read before the branches are back.
    final result = await auth.startDemo('pharmacy');
    expect(result.isRight(), isTrue, reason: '$result');
    guard.setAuthenticated(true);
    await readDashboard();

    await branches.startSession();
    expect(branches.state.selectedBranchId, 'branch-2');
    await readDashboard();

    expect(
      await db.select(db.masterDataCacheTable).get(),
      isEmpty,
      reason: 'another business signed in: the old one is wiped',
    );
  });
}
