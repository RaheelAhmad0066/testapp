import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'blocs/auth/auth_bloc.dart';
import 'blocs/camera/camera_bloc.dart';
import 'blocs/permission/permission_bloc.dart';
import 'blocs/recording/recording_bloc.dart';
import 'blocs/agora/agora_bloc.dart';
import 'blocs/stream_request/stream_request_bloc.dart';
import 'blocs/owner_stream/owner_stream_bloc.dart';
import 'core/constants/app_constants.dart';
import 'core/di/injection.dart';
import 'core/theme/app_theme.dart';
import 'router.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: AppConstants.supabaseUrl,
    anonKey: AppConstants.supabaseAnonKey,
  );

  setupDependencies();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => sl<AuthBloc>()..add(const AuthCheckRequested())),
        BlocProvider(create: (_) => sl<CameraBloc>()),
        BlocProvider(create: (_) => sl<PermissionBloc>()),
        BlocProvider(create: (_) => sl<RecordingBloc>()),
        BlocProvider(create: (_) => sl<AgoraBloc>()),
        BlocProvider(create: (_) => sl<StreamRequestBloc>()),
        BlocProvider(create: (_) => sl<OwnerStreamBloc>()),
      ],
      child: const _AppRoot(),
    );
  }
}

class _AppRoot extends StatelessWidget {
  const _AppRoot();

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Surveillance App',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: appRouter,
    );
  }
}
