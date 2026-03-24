import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/recording_repository.dart';
import '../../data/repositories/stream_repository.dart';
import '../../blocs/auth/auth_bloc.dart';
import '../../blocs/camera/camera_bloc.dart';
import '../../blocs/permission/permission_bloc.dart';
import '../../blocs/recording/recording_bloc.dart';
import '../../blocs/agora/agora_bloc.dart';
import '../../blocs/stream_request/stream_request_bloc.dart';
import '../../blocs/owner_stream/owner_stream_bloc.dart';

final sl = GetIt.instance;

void setupDependencies() {
  // ── Supabase client ───────────────────────────────────────────────────────
  sl.registerLazySingleton<SupabaseClient>(() => Supabase.instance.client);

  // ── Repositories ──────────────────────────────────────────────────────────
  sl.registerLazySingleton<AuthRepository>(
    () => AuthRepository(client: sl()),
  );
  sl.registerLazySingleton<RecordingRepository>(
    () => RecordingRepository(client: sl()),
  );
  sl.registerLazySingleton<StreamRepository>(
    () => StreamRepository(client: sl()),
  );

  // ── BLoCs ─────────────────────────────────────────────────────────────────
  sl.registerFactory<AuthBloc>(() => AuthBloc(authRepository: sl()));
  sl.registerFactory<CameraBloc>(() => CameraBloc());
  sl.registerFactory<PermissionBloc>(() => PermissionBloc());
  sl.registerFactory<RecordingBloc>(() => RecordingBloc(recordingRepository: sl()));
  sl.registerFactory<AgoraBloc>(() => AgoraBloc(streamRepository: sl()));
  sl.registerFactory<StreamRequestBloc>(() => StreamRequestBloc(streamRepository: sl()));
  sl.registerFactory<OwnerStreamBloc>(() => OwnerStreamBloc(streamRepository: sl()));
}
