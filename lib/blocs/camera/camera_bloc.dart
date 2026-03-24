import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:camera/camera.dart';
import 'package:permission_handler/permission_handler.dart';

part 'camera_event.dart';
part 'camera_state.dart';

class CameraBloc extends Bloc<CameraEvent, CameraState> {
  List<CameraDescription> _cameras = [];
  int _selectedIndex = 0;
  bool _flashOn = false;
  bool _audioEnabled = true;

  CameraBloc() : super(const CameraInitial()) {
    on<CameraInitialized>(_onInit);
    on<CameraFlashToggled>(_onFlashToggle);
    on<CameraSwitched>(_onSwitch);
    on<CameraAudioToggled>(_onAudioToggle);
  }

  Future<void> _onInit(CameraInitialized event, Emitter<CameraState> emit) async {
    emit(const CameraLoading());
    try {
      await Permission.camera.request();
      await Permission.microphone.request();

      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        emit(const CameraError('No cameras found'));
        return;
      }
      await _startCamera(emit);
    } catch (e) {
      emit(CameraError(e.toString()));
    }
  }

  Future<void> _onFlashToggle(CameraFlashToggled event, Emitter<CameraState> emit) async {
    final current = state;
    if (current is! CameraReady || current.isFrontCamera) return;
    _flashOn = !_flashOn;
    await current.controller.setFlashMode(_flashOn ? FlashMode.torch : FlashMode.off);
    emit(current.copyWith(flashOn: _flashOn));
  }

  Future<void> _onSwitch(CameraSwitched event, Emitter<CameraState> emit) async {
    if (_cameras.length < 2) return;
    emit(const CameraLoading());
    _selectedIndex = _selectedIndex == 0 ? 1 : 0;
    if (_selectedIndex == 1) _flashOn = false; // no flash on front
    await _startCamera(emit);
  }

  Future<void> _onAudioToggle(CameraAudioToggled event, Emitter<CameraState> emit) async {
    emit(const CameraLoading());
    _audioEnabled = !_audioEnabled;
    await _startCamera(emit);
  }

  Future<void> _startCamera(Emitter<CameraState> emit) async {
    // dispose previous controller if ready
    if (state is CameraReady) {
      await (state as CameraReady).controller.dispose();
    }

    final controller = CameraController(
      _cameras[_selectedIndex],
      ResolutionPreset.high,
      enableAudio: _audioEnabled,
    );

    await controller.initialize();

    emit(CameraReady(
      controller: controller,
      flashOn: _flashOn,
      audioEnabled: _audioEnabled,
      isFrontCamera: _selectedIndex == 1,
    ));
  }

  @override
  Future<void> close() async {
    if (state is CameraReady) {
      await (state as CameraReady).controller.dispose();
    }
    super.close();
  }
}
