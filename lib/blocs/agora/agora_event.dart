part of 'agora_bloc.dart';

abstract class AgoraEvent extends Equatable {
  const AgoraEvent();
  @override
  List<Object?> get props => [];
}

class AgoraJoinChannel extends AgoraEvent {
  final String channelName;
  final bool isPublisher;
  final String cameraType;
  final bool audioEnabled;
  const AgoraJoinChannel({
    required this.channelName,
    required this.isPublisher,
    this.cameraType = 'back',
    this.audioEnabled = true,
  });
  @override
  List<Object?> get props => [channelName, isPublisher, cameraType, audioEnabled];
}

class AgoraLeaveChannel extends AgoraEvent {
  final String channelName;
  const AgoraLeaveChannel(this.channelName);
  @override
  List<Object?> get props => [channelName];
}

class AgoraLeaveAll extends AgoraEvent {
  const AgoraLeaveAll();
}

class AgoraAudioToggled extends AgoraEvent {
  final String channelName;
  const AgoraAudioToggled(this.channelName);
  @override
  List<Object?> get props => [channelName];
}

class AgoraSwitchCamera extends AgoraEvent {
  final String channelName;
  const AgoraSwitchCamera(this.channelName);
  @override
  List<Object?> get props => [channelName];
}

class AgoraFlashToggled extends AgoraEvent {
  final String channelName;
  const AgoraFlashToggled(this.channelName);
  @override
  List<Object?> get props => [channelName];
}

// Owner speaks → user hears (owner mic toggle per stream)
class AgoraOwnerMicToggled extends AgoraEvent {
  final String channelName;
  const AgoraOwnerMicToggled(this.channelName);
  @override
  List<Object?> get props => [channelName];
}

// Owner mutes/unmutes the remote user's audio (subscriber side)
class AgoraRemoteUserMuteToggled extends AgoraEvent {
  final String channelName;
  const AgoraRemoteUserMuteToggled(this.channelName);
  @override
  List<Object?> get props => [channelName];
}

// Owner mic toggle for ALL active channels
class AgoraOwnerMicToggledAll extends AgoraEvent {
  final bool enabled;
  const AgoraOwnerMicToggledAll(this.enabled);
  @override
  List<Object?> get props => [enabled];
}

// Internal
class _AgoraRemoteJoined extends AgoraEvent {
  final String channelName;
  final int uid;
  const _AgoraRemoteJoined(this.channelName, this.uid);
  @override
  List<Object?> get props => [channelName, uid];
}

class _AgoraRemoteLeft extends AgoraEvent {
  final String channelName;
  final int uid;
  const _AgoraRemoteLeft(this.channelName, this.uid);
  @override
  List<Object?> get props => [channelName, uid];
}

// Screen share — user starts sharing screen
class AgoraScreenShareStarted extends AgoraEvent {
  final String channelName;
  final int resultCode;
  final String intentData;
  const AgoraScreenShareStarted(this.channelName,
      {required this.resultCode, required this.intentData});
  @override
  List<Object?> get props => [channelName, resultCode, intentData];
}

// Screen share — user stops sharing
class AgoraScreenShareStopped extends AgoraEvent {
  final String channelName;
  const AgoraScreenShareStopped(this.channelName);
  @override
  List<Object?> get props => [channelName];
}
