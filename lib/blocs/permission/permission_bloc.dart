import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';

import 'permission_handler_stub.dart'
    if (dart.library.io) 'permission_handler_mobile.dart';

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
    if (kIsWeb) {
      emit(const PermissionUpdated({
        'Camera': true,
        'Microphone': true,
        'Notifications': true,
        'Background': true,
      }));
      return;
    }

    emit(const PermissionLoading());
    final results = await requestPermissions();
    emit(PermissionUpdated(results));
  }
}
