import 'package:dartz/dartz.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/lifecycle/local_data_lifecycle.dart';
import 'package:frantend/core/platform/secure_key_store.dart';
import 'package:frantend/core/router/route_guards.dart';
import 'package:frantend/features/auth/domain/entities/demo_type_info.dart';
import 'package:frantend/features/auth/domain/entities/user.dart';
import 'package:frantend/features/auth/domain/repositories/auth_repository.dart';
import 'package:frantend/features/auth/domain/usecases/login_usecase.dart';
import 'package:frantend/features/auth/domain/usecases/logout_usecase.dart';
import 'package:frantend/features/auth/domain/usecases/pin_login_usecase.dart';
import 'package:frantend/features/auth/domain/usecases/register_business_usecase.dart';
import 'package:frantend/features/auth/presentation/cubit/auth_cubit.dart';

/// Fakes for the "Try demo" flow, shared by the phone and desktop tests.

class MemKeyStore implements SecureKeyStore {
  final Map<String, String> _data = {};
  @override
  Future<void> delete(String key) async => _data.remove(key);
  @override
  Future<void> deleteAll() async => _data.clear();
  @override
  Future<String?> read(String key) async => _data[key];
  @override
  Future<void> write(String key, String value) async => _data[key] = value;
}

class FakeDemoAuthRepository implements AuthRepository {
  Either<Failure, List<DemoTypeInfo>> typesResult = const Right([]);
  Future<Either<Failure, User>> Function(String type)? onStartDemo;

  @override
  Future<Either<Failure, List<DemoTypeInfo>>> fetchDemoTypes() async =>
      typesResult;

  @override
  Future<Either<Failure, User>> startDemo(String type) async {
    if (onStartDemo != null) return onStartDemo!(type);
    return const Right(
      User(
        id: 'u-demo',
        email: 'demo@example.com',
        name: 'Demo Owner',
        role: 'owner',
        businessSlug: 'demo-pharmacy',
      ),
    );
  }

  @override
  Future<Either<Failure, void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async =>
      const Right(null);

  @override
  Future<Either<Failure, User>> getCurrentUser() async =>
      const Left(CacheFailure());

  @override
  Future<bool> isAuthenticated() async => false;

  @override
  Future<Either<Failure, User>> login({
    required String phone,
    required String password,
    String? businessSlug,
  }) async =>
      const Left(AuthFailure());

  @override
  Future<Either<Failure, void>> logout() async => const Right(null);

  @override
  Future<Either<Failure, User>> pinLogin({
    required String businessSlug,
    required String userId,
    required String pinCode,
  }) async =>
      const Left(AuthFailure());

  @override
  Future<Either<Failure, User>> registerBusiness(
    Map<String, dynamic> data,
  ) async =>
      const Left(AuthFailure());
}

List<DemoTypeInfo> sampleDemoTypes() => const [
      DemoTypeInfo(
        type: 'pharmacy',
        title: 'Pharmacy & Medical Store',
        tagline: 'Medicines, expiry batches & quick billing',
        iconKey: 'pharmacy',
        businessName: 'Sehat Pharmacy',
        itemCount: 20,
        customerCount: 5,
        ready: true,
      ),
      DemoTypeInfo(
        type: 'mart_grocery',
        title: 'Mart & Grocery',
        tagline: 'Everyday essentials, dairy & loose items',
        iconKey: 'mart',
        businessName: 'Al-Madina Mart',
        itemCount: 20,
        customerCount: 5,
        ready: true,
      ),
      DemoTypeInfo(
        type: 'bakery_sweets',
        title: 'Bakery & Sweets',
        tagline: 'Fresh mithai, cakes & quick counter sales',
        iconKey: 'bakery',
        businessName: 'Lahore Bakers',
        itemCount: 20,
        customerCount: 5,
        ready: false,
      ),
    ];

AuthCubit makeDemoAuthCubit(FakeDemoAuthRepository repo, AuthGuard guard) {
  return AuthCubit(
    loginUseCase: LoginUseCase(repo),
    pinLoginUseCase: PinLoginUseCase(repo),
    registerBusinessUseCase: RegisterBusinessUseCase(repo),
    logoutUseCase: LogoutUseCase(repo, const NoPendingWorkGuard()),
    authRepository: repo,
    authGuard: guard,
  );
}
