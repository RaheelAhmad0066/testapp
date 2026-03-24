part of 'camera_bloc.dart';

abstract class CameraEvent extends Equatable {
  const CameraEvent();
  @override
  List<Object?> get props => [];
}

class CameraInitialized extends CameraEvent {
  const CameraInitialized();
}

class CameraFlashToggled extends CameraEvent {
  const CameraFlashToggled();
}

class CameraSwitched extends CameraEvent {
  const CameraSwitched();
}

class CameraAudioToggled extends CameraEvent {
  const CameraAudioToggled();
}
