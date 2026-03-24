part of 'camera_bloc.dart';

abstract class CameraState extends Equatable {
  const CameraState();
  @override
  List<Object?> get props => [];
}

class CameraInitial extends CameraState {
  const CameraInitial();
}

class CameraLoading extends CameraState {
  const CameraLoading();
}

class CameraReady extends CameraState {
  final CameraController controller;
  final bool flashOn;
  final bool audioEnabled;
  final bool isFrontCamera;

  const CameraReady({
    required this.controller,
    required this.flashOn,
    required this.audioEnabled,
    required this.isFrontCamera,
  });

  CameraReady copyWith({
    CameraController? controller,
    bool? flashOn,
    bool? audioEnabled,
    bool? isFrontCamera,
  }) {
    return CameraReady(
      controller: controller ?? this.controller,
      flashOn: flashOn ?? this.flashOn,
      audioEnabled: audioEnabled ?? this.audioEnabled,
      isFrontCamera: isFrontCamera ?? this.isFrontCamera,
    );
  }

  @override
  List<Object?> get props => [flashOn, audioEnabled, isFrontCamera];
}

class CameraError extends CameraState {
  final String message;
  const CameraError(this.message);
  @override
  List<Object?> get props => [message];
}
