import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../data/repositories/recording_repository.dart';
import '../../core/errors/failures.dart';

part 'recording_event.dart';
part 'recording_state.dart';

class RecordingBloc extends Bloc<RecordingEvent, RecordingState> {
  final RecordingRepository _repo;
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];

  RecordingBloc({required RecordingRepository recordingRepository})
      : _repo = recordingRepository,
        super(const RecordingIdle()) {
    on<RecordingStarted>(_onStart);
    on<RecordingStopped>(_onStop);
    on<RecordingUploaded>(_onUpload);
  }

  Future<void> _onStart(RecordingStarted event, Emitter<RecordingState> emit) async {
    try {
      final camPerm = await Permission.camera.request();
      final micPerm = await Permission.microphone.request();

      if (!camPerm.isGranted || !micPerm.isGranted) {
        emit(const RecordingError(
          PermissionFailure('Camera or microphone permission denied.'),
        ));
        return;
      }

      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        emit(const RecordingError(CameraFailure('No camera found on device.')));
        return;
      }

      _cameraController = CameraController(
        _cameras.first,
        ResolutionPreset.medium,
        enableAudio: true,
      );
      await _cameraController!.initialize();
      await _cameraController!.startVideoRecording();
      await _repo.setRecordingStatus(event.userId, true);

      emit(RecordingInProgress(
        userId: event.userId,
        startedAt: DateTime.now(),
      ));
    } catch (e) {
      emit(RecordingError(RecordingFailure(e.toString())));
    }
  }

  Future<void> _onStop(RecordingStopped event, Emitter<RecordingState> emit) async {
    if (_cameraController == null || state is! RecordingInProgress) return;
    final currentState = state as RecordingInProgress;

    emit(const RecordingUploading());
    try {
      final file = await _cameraController!.stopVideoRecording();
      await _cameraController!.dispose();
      _cameraController = null;

      await _repo.setRecordingStatus(currentState.userId, false);
      add(RecordingUploaded(file.path, currentState.userId));
    } catch (e) {
      emit(RecordingError(RecordingFailure(e.toString())));
    }
  }

  Future<void> _onUpload(RecordingUploaded event, Emitter<RecordingState> emit) async {
    try {
      final url = await _repo.uploadRecording(event.userId, event.filePath);
      emit(RecordingUploadDone(url));
    } on StorageFailure catch (e) {
      emit(RecordingError(e));
    } catch (e) {
      emit(RecordingError(StorageFailure(e.toString())));
    }
  }

  @override
  Future<void> close() async {
    await _cameraController?.dispose();
    return super.close();
  }
}
