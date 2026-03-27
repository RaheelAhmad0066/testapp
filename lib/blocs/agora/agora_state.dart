part of 'agora_bloc.dart';

abstract class AgoraState extends Equatable {
  const AgoraState();
  @override
  List<Object?> get props => [];
}

class AgoraInitial extends AgoraState {
  const AgoraInitial();
}

// Represents one active stream session
class StreamSession extends Equatable {
  final RtcEngine engine;
  final String channelName;
  final bool isPublisher;
  final int? remoteUid;
  final bool audioEnabled;
  final bool isFrontCamera;
  final bool flashOn;
  final bool ownerMicEnabled;
  final bool remoteUserMuted;
  final bool isScreenShare;

  const StreamSession({
    required this.engine,
    required this.channelName,
    required this.isPublisher,
    required this.remoteUid,
    required this.audioEnabled,
    required this.isFrontCamera,
    this.flashOn = false,
    this.ownerMicEnabled = false,
    this.remoteUserMuted = false,
    this.isScreenShare = false,
  });

  StreamSession copyWith({
    int? remoteUid,
    bool? audioEnabled,
    bool? isFrontCamera,
    bool? flashOn,
    bool? ownerMicEnabled,
    bool? remoteUserMuted,
    bool clearRemoteUid = false,
  }) {
    return StreamSession(
      engine: engine,
      channelName: channelName,
      isPublisher: isPublisher,
      remoteUid: clearRemoteUid ? null : (remoteUid ?? this.remoteUid),
      audioEnabled: audioEnabled ?? this.audioEnabled,
      isFrontCamera: isFrontCamera ?? this.isFrontCamera,
      flashOn: flashOn ?? this.flashOn,
      ownerMicEnabled: ownerMicEnabled ?? this.ownerMicEnabled,
      remoteUserMuted: remoteUserMuted ?? this.remoteUserMuted,
      isScreenShare: isScreenShare,
    );
  }

  @override
  List<Object?> get props =>
      [channelName, isPublisher, remoteUid, audioEnabled, isFrontCamera, flashOn, ownerMicEnabled, remoteUserMuted, isScreenShare];
}

class AgoraMultiState extends AgoraState {
  final Map<String, StreamSession> sessions; // channelName → session
  final Map<String, bool> loading; // channelName → isLoading
  final Map<String, String> errors; // channelName → errorMsg

  const AgoraMultiState({
    this.sessions = const {},
    this.loading = const {},
    this.errors = const {},
  });

  AgoraMultiState copyWith({
    Map<String, StreamSession>? sessions,
    Map<String, bool>? loading,
    Map<String, String>? errors,
  }) {
    return AgoraMultiState(
      sessions: sessions ?? this.sessions,
      loading: loading ?? this.loading,
      errors: errors ?? this.errors,
    );
  }

  bool isLoading(String ch) => loading[ch] == true;
  StreamSession? session(String ch) => sessions[ch];
  String? error(String ch) => errors[ch];

  @override
  List<Object?> get props => [sessions, loading, errors];
}

// Keep these for backward compat with user screen (single stream)
class AgoraLoading extends AgoraState {
  const AgoraLoading();
}

class AgoraJoined extends AgoraState {
  final RtcEngine engine;
  final String channelName;
  final bool isPublisher;
  final int? remoteUid;
  final bool audioEnabled;
  final bool isFrontCamera;

  const AgoraJoined({
    required this.engine,
    required this.channelName,
    required this.isPublisher,
    required this.remoteUid,
    required this.audioEnabled,
    required this.isFrontCamera,
  });

  AgoraJoined copyWith({
    int? remoteUid,
    bool? audioEnabled,
    bool? isFrontCamera,
    bool clearRemoteUid = false,
  }) {
    return AgoraJoined(
      engine: engine,
      channelName: channelName,
      isPublisher: isPublisher,
      remoteUid: clearRemoteUid ? null : (remoteUid ?? this.remoteUid),
      audioEnabled: audioEnabled ?? this.audioEnabled,
      isFrontCamera: isFrontCamera ?? this.isFrontCamera,
    );
  }

  @override
  List<Object?> get props =>
      [channelName, isPublisher, remoteUid, audioEnabled, isFrontCamera];
}

class AgoraError extends AgoraState {
  final String message;
  const AgoraError(this.message);
  @override
  List<Object?> get props => [message];
}
