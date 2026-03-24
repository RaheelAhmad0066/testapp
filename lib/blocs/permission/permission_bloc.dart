import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:permission_handler/permission_handler.dart';

part 'permission_event.dart';
part 'permission_state.dart';

class PermissionBloc extends Bloc<PermissionEvent, PermissionState> {
  PermissionBloc() : super(const PermissionInitial()) {
    on<PermissionRequested>(_onRequested);
  }

  Future<void> _onRequested(
    PermissionRequested event,
    Emitter<PermissionState> emit,
  ) async {
    emit(const PermissionLoading());

    final results = await [
      Permission.camera,
      Permission.microphone,
      Permission.notification,
      Permission.ignoreBatteryOptimizations,
    ].request();

    emit(PermissionUpdated({
      'Camera': results[Permission.camera]?.isGranted ?? false,
      'Microphone': results[Permission.microphone]?.isGranted ?? false,
      'Notifications': results[Permission.notification]?.isGranted ?? false,
      'Background': results[Permission.ignoreBatteryOptimizations]?.isGranted ?? false,
    }));
  }
}
