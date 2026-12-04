import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:frantend/core/error/failures.dart';
import 'package:frantend/core/utils/image_urls.dart';
import 'package:frantend/features/auth/domain/entities/demo_type_info.dart';
import 'package:frantend/features/auth/domain/repositories/auth_repository.dart';
import 'package:frantend/features/auth/presentation/cubit/auth_cubit.dart';

/// "Choose your business" for trying a demo: the list of demo businesses and
/// signing in to one. Shared by the phone screen and the desktop screen; only
/// the layout differs.
class DemoTypesState {
  const DemoTypesState({
    this.loading = true,
    this.failure,
    this.types = const [],
    this.starting,
    this.startError,
  });

  final bool loading;
  final Failure? failure;
  final List<DemoTypeInfo> types;

  /// The business being opened (a demo sign-in is under way).
  final DemoTypeInfo? starting;

  /// Why the last sign-in did not work.
  final String? startError;

  DemoTypesState copyWith({
    bool? loading,
    Failure? failure,
    bool clearFailure = false,
    List<DemoTypeInfo>? types,
    DemoTypeInfo? starting,
    bool clearStarting = false,
    String? startError,
    bool clearStartError = false,
  }) =>
      DemoTypesState(
        loading: loading ?? this.loading,
        failure: clearFailure ? null : (failure ?? this.failure),
        types: types ?? this.types,
        starting: clearStarting ? null : (starting ?? this.starting),
        startError: clearStartError ? null : (startError ?? this.startError),
      );
}

class DemoTypesCubit extends Cubit<DemoTypesState> {
  DemoTypesCubit({
    required AuthRepository repository,
    required AuthCubit authCubit,
  })  : _repository = repository,
        _authCubit = authCubit,
        super(const DemoTypesState());

  final AuthRepository _repository;
  final AuthCubit _authCubit;

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearFailure: true));
    final result = await _repository.fetchDemoTypes();
    if (isClosed) return;
    result.fold(
      (failure) => emit(state.copyWith(loading: false, failure: failure)),
      (types) => emit(
        state.copyWith(loading: false, types: types, clearFailure: true),
      ),
    );
  }

  /// Signs in to [item]'s demo business. True when signed in; otherwise the
  /// reason is in [DemoTypesState.startError].
  Future<bool> start(DemoTypeInfo item) async {
    if (!item.ready || state.starting != null) return false;
    emit(state.copyWith(starting: item, clearStartError: true));
    final error = await _authCubit.startDemo(item.type);
    if (isClosed) return error == null;
    if (error == null) return true;
    emit(state.copyWith(clearStarting: true, startError: error));
    return false;
  }

  void dismissError() => emit(state.copyWith(clearStartError: true));
}

/// The cover of a demo business: a Cloudinary copy sized for a card, cached
/// on disk, decoded at the card's width. The same provider (and cache key)
/// for the card and for precaching, on the phone and on the desktop.
ImageProvider? demoCoverProvider(String? url) {
  final sized = ImageUrls.cover(ImageUrls.absolute(url));
  if (sized == null) return null;
  return ResizeImage(
    CachedNetworkImageProvider(sized),
    width: ImageUrls.coverWidth,
  );
}
