import 'dart:async';
import 'dart:developer' as dev;
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/constants/app_constants.dart';
import '../../data/repositories/stream_repository.dart';

part 'agora_event.dart';
part 'agora_state.dart';

class AgoraBloc extends Bloc<AgoraEvent, AgoraState> {
  final StreamRepository _streamRepo;

  // Multi-stream: one engine per channel
  final Map<String, RtcEngine> _engines = {};
  // For user (single publisher) — pending uid before AgoraJoined emitted
  int? _pendingRemoteUid;

  AgoraBloc({required StreamRepository streamRepository})
      : _streamRepo = streamRepository,
        super(const AgoraMultiState()) {
    on<AgoraJoinChannel>(_onJoin);
    on<AgoraLeaveChannel>(_onLeave);
    on<AgoraLeaveAll>(_onLeaveAll);
    on<AgoraAudioToggled>(_onAudioToggle);
    on<AgoraSwitchCamera>(_onSwitchCamera);
    on<AgoraFlashToggled>(_onFlashToggle);
    on<AgoraOwnerMicToggled>(_onOwnerMicToggle);
    on<AgoraRemoteUserMuteToggled>(_onRemoteUserMuteToggle);
    on<AgoraOwnerMicToggledAll>(_onOwnerMicToggleAll);
    on<_AgoraRemoteJoined>(_onRemoteJoined);
    on<_AgoraRemoteLeft>(_onRemoteLeft);
    on<AgoraScreenShareStarted>(_onScreenShareStart);
    on<AgoraScreenShareStopped>(_onScreenShareStop);
  }

  AgoraMultiState get _ms => state is AgoraMultiState
      ? state as AgoraMultiState
      : const AgoraMultiState();

  Future<void> _onJoin(AgoraJoinChannel event, Emitter<AgoraState> emit) async {
    final ch = event.channelName;
    dev.log('[AgoraBloc] Joining: $ch | publisher: ${event.isPublisher}');

    // Mark loading
    emit(_ms.copyWith(loading: {..._ms.loading, ch: true}));

    try {
      final tokenResult = await _streamRepo.fetchToken(
        channelName: ch,
        uid: 0,
        isPublisher: event.isPublisher,
      );
      if (tokenResult == null) {
        emit(_ms.copyWith(
          loading: {..._ms.loading, ch: false},
          errors: {..._ms.errors, ch: 'Failed to get token'},
        ));
        return;
      }
      dev.log('[AgoraBloc] Token OK uid:${tokenResult.uid}');

      // Release old engine for this channel if any
      await _engines[ch]?.leaveChannel();
      await _engines[ch]?.release();

      final engine = createAgoraRtcEngine();
      _engines[ch] = engine;

      await engine.initialize(RtcEngineContext(appId: AppConstants.agoraAppId));
      await engine.setChannelProfile(ChannelProfileType.channelProfileLiveBroadcasting);
      await engine.setClientRole(
        role: event.isPublisher
            ? ClientRoleType.clientRoleBroadcaster
            : ClientRoleType.clientRoleAudience,
      );
      await engine.enableVideo();
      await engine.enableAudio();

      engine.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (connection, elapsed) {
          dev.log('[AgoraBloc] ✅ joined $ch uid:${connection.localUid}');
        },
        onUserJoined: (connection, remoteUid, elapsed) {
          dev.log('[AgoraBloc] ✅ remoteJoined $ch uid:$remoteUid');
          add(_AgoraRemoteJoined(ch, remoteUid));
        },
        onUserOffline: (connection, remoteUid, reason) {
          dev.log('[AgoraBloc] remoteLeft $ch uid:$remoteUid');
          add(_AgoraRemoteLeft(ch, remoteUid));
        },
        onError: (err, msg) => dev.log('[AgoraBloc] ❌ $ch error:$err $msg'),
        onConnectionStateChanged: (connection, s, reason) =>
            dev.log('[AgoraBloc] $ch state:$s reason:$reason'),
        onRequestToken: (connection) =>
            dev.log('[AgoraBloc] ❌ token invalid/expired for $ch'),
      ));

      if (event.isPublisher) {
        await engine.startPreview();
        if (event.cameraType == 'front') await engine.switchCamera();
      }

      await engine.joinChannel(
        token: tokenResult.token,
        channelId: ch,
        uid: tokenResult.uid,
        options: ChannelMediaOptions(
          autoSubscribeVideo: !event.isPublisher,
          autoSubscribeAudio: !event.isPublisher,
          publishCameraTrack: event.isPublisher,
          publishMicrophoneTrack: event.isPublisher && event.audioEnabled,
          clientRoleType: event.isPublisher
              ? ClientRoleType.clientRoleBroadcaster
              : ClientRoleType.clientRoleAudience,
          channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
          audienceLatencyLevel: event.isPublisher
              ? null
              : AudienceLatencyLevelType.audienceLatencyLevelLowLatency,
        ),
      );

      if (!event.audioEnabled) await engine.muteLocalAudioStream(true);

      final session = StreamSession(
        engine: engine,
        channelName: ch,
        isPublisher: event.isPublisher,
        remoteUid: _pendingRemoteUid,
        audioEnabled: event.audioEnabled,
        isFrontCamera: event.cameraType == 'front',
      );
      _pendingRemoteUid = null;

      final newSessions = Map<String, StreamSession>.from(_ms.sessions);
      newSessions[ch] = session;
      final newLoading = Map<String, bool>.from(_ms.loading);
      newLoading.remove(ch);
      final newErrors = Map<String, String>.from(_ms.errors);
      newErrors.remove(ch);

      emit(_ms.copyWith(sessions: newSessions, loading: newLoading, errors: newErrors));
      dev.log('[AgoraBloc] session emitted for $ch');
    } catch (e) {
      dev.log('[AgoraBloc] ❌ join exception: $e');
      emit(_ms.copyWith(
        loading: {..._ms.loading, ch: false},
        errors: {..._ms.errors, ch: e.toString()},
      ));
    }
  }

  Future<void> _onLeave(AgoraLeaveChannel event, Emitter<AgoraState> emit) async {
    final ch = event.channelName;
    await _engines[ch]?.leaveChannel();
    await _engines[ch]?.release();
    _engines.remove(ch);

    final newSessions = Map<String, StreamSession>.from(_ms.sessions)..remove(ch);
    final newLoading = Map<String, bool>.from(_ms.loading)..remove(ch);
    final newErrors = Map<String, String>.from(_ms.errors)..remove(ch);
    emit(_ms.copyWith(sessions: newSessions, loading: newLoading, errors: newErrors));
  }

  Future<void> _onLeaveAll(AgoraLeaveAll event, Emitter<AgoraState> emit) async {
    for (final e in _engines.values) {
      await e.leaveChannel();
      await e.release();
    }
    _engines.clear();
    emit(const AgoraMultiState());
  }

  Future<void> _onAudioToggle(AgoraAudioToggled event, Emitter<AgoraState> emit) async {
    final ch = event.channelName;
    final s = _ms.sessions[ch];
    if (s == null) return;
    final newAudio = !s.audioEnabled;
    await _engines[ch]?.muteLocalAudioStream(!newAudio);
    final newSessions = Map<String, StreamSession>.from(_ms.sessions);
    newSessions[ch] = s.copyWith(audioEnabled: newAudio);
    emit(_ms.copyWith(sessions: newSessions));
  }

  Future<void> _onSwitchCamera(AgoraSwitchCamera event, Emitter<AgoraState> emit) async {
    final ch = event.channelName;
    final s = _ms.sessions[ch];
    if (s == null) return;
    await _engines[ch]?.switchCamera();
    final newSessions = Map<String, StreamSession>.from(_ms.sessions);
    newSessions[ch] = s.copyWith(isFrontCamera: !s.isFrontCamera);
    emit(_ms.copyWith(sessions: newSessions));
  }

  Future<void> _onFlashToggle(AgoraFlashToggled event, Emitter<AgoraState> emit) async {
    final ch = event.channelName;
    final s = _ms.sessions[ch];
    if (s == null) return;
    final newFlash = !s.flashOn;
    await _engines[ch]?.setCameraTorchOn(newFlash);
    final newSessions = Map<String, StreamSession>.from(_ms.sessions);
    newSessions[ch] = s.copyWith(flashOn: newFlash);
    emit(_ms.copyWith(sessions: newSessions));
  }

  Future<void> _onOwnerMicToggle(AgoraOwnerMicToggled event, Emitter<AgoraState> emit) async {
    final ch = event.channelName;
    final s = _ms.sessions[ch];
    if (s == null) return;
    final newMic = !s.ownerMicEnabled;
    await _engines[ch]?.muteLocalAudioStream(!newMic);
    await _engines[ch]?.updateChannelMediaOptions(ChannelMediaOptions(
      publishMicrophoneTrack: newMic,
    ));
    final newSessions = Map<String, StreamSession>.from(_ms.sessions);
    newSessions[ch] = s.copyWith(ownerMicEnabled: newMic);
    emit(_ms.copyWith(sessions: newSessions));
  }

  Future<void> _onRemoteUserMuteToggle(
      AgoraRemoteUserMuteToggled event, Emitter<AgoraState> emit) async {
    final ch = event.channelName;
    final s = _ms.sessions[ch];
    if (s == null) return;
    final newMuted = !s.remoteUserMuted;
    // Mute/unmute the remote user's audio stream on owner's side
    if (s.remoteUid != null) {
      await _engines[ch]?.muteRemoteAudioStream(
        uid: s.remoteUid!,
        mute: newMuted,
      );
    }
    final newSessions = Map<String, StreamSession>.from(_ms.sessions);
    newSessions[ch] = s.copyWith(remoteUserMuted: newMuted);
    emit(_ms.copyWith(sessions: newSessions));
  }

  Future<void> _onOwnerMicToggleAll(
      AgoraOwnerMicToggledAll event, Emitter<AgoraState> emit) async {
    final newSessions = Map<String, StreamSession>.from(_ms.sessions);
    for (final ch in _ms.sessions.keys) {
      final s = _ms.sessions[ch]!;
      if (!s.isPublisher) {
        await _engines[ch]?.muteLocalAudioStream(!event.enabled);
        await _engines[ch]?.updateChannelMediaOptions(ChannelMediaOptions(
          publishMicrophoneTrack: event.enabled,
        ));
        newSessions[ch] = s.copyWith(ownerMicEnabled: event.enabled);
      }
    }
    emit(_ms.copyWith(sessions: newSessions));
  }

  void _onRemoteJoined(_AgoraRemoteJoined event, Emitter<AgoraState> emit) {
    final ch = event.channelName;
    final s = _ms.sessions[ch];
    if (s != null) {
      final newSessions = Map<String, StreamSession>.from(_ms.sessions);
      newSessions[ch] = s.copyWith(remoteUid: event.uid);
      emit(_ms.copyWith(sessions: newSessions));
    } else {
      _pendingRemoteUid = event.uid;
    }
  }

  void _onRemoteLeft(_AgoraRemoteLeft event, Emitter<AgoraState> emit) {
    final ch = event.channelName;
    final s = _ms.sessions[ch];
    if (s != null) {
      final newSessions = Map<String, StreamSession>.from(_ms.sessions);
      newSessions[ch] = s.copyWith(clearRemoteUid: true);
      emit(_ms.copyWith(sessions: newSessions));
    }
  }

  @override
  Future<void> close() async {
    for (final e in _engines.values) {
      await e.leaveChannel();
      await e.release();
    }
    _engines.clear();
    return super.close();
  }

  Future<void> _onScreenShareStart(
      AgoraScreenShareStarted event, Emitter<AgoraState> emit) async {
    final ch = '${event.channelName}_screen';
    dev.log('[AgoraBloc] Screen share start: $ch');

    emit(_ms.copyWith(loading: {..._ms.loading, ch: true}));

    try {
      final tokenResult = await _streamRepo.fetchToken(
        channelName: ch,
        uid: 0,
        isPublisher: true,
      );
      if (tokenResult == null) {
        emit(_ms.copyWith(
          loading: {..._ms.loading, ch: false},
          errors: {..._ms.errors, ch: 'Token failed'},
        ));
        return;
      }

      await _engines[ch]?.leaveChannel();
      await _engines[ch]?.release();

      final engine = createAgoraRtcEngine();
      _engines[ch] = engine;

      await engine.initialize(
          RtcEngineContext(appId: AppConstants.agoraAppId));
      await engine.setChannelProfile(
          ChannelProfileType.channelProfileLiveBroadcasting);
      await engine.setClientRole(
          role: ClientRoleType.clientRoleBroadcaster);
      await engine.enableVideo();

      engine.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (connection, elapsed) =>
            dev.log('[AgoraBloc] ✅ screen share joined $ch'),
        onError: (err, msg) =>
            dev.log('[AgoraBloc] ❌ screen share error: $err $msg'),
      ));

      // Start screen capture — Android handles MediaProjection internally
      await engine.startScreenCapture(
        const ScreenCaptureParameters2(
          captureAudio: false,
          captureVideo: true,
        ),
      );

      await engine.joinChannel(
        token: tokenResult.token,
        channelId: ch,
        uid: tokenResult.uid,
        options: const ChannelMediaOptions(
          publishScreenCaptureVideo: true,
          publishScreenCaptureAudio: false,
          publishCameraTrack: false,
          publishMicrophoneTrack: false,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          channelProfile:
              ChannelProfileType.channelProfileLiveBroadcasting,
        ),
      );

      final session = StreamSession(
        engine: engine,
        channelName: ch,
        isPublisher: true,
        remoteUid: null,
        audioEnabled: false,
        isFrontCamera: false,
        isScreenShare: true,
      );

      final newSessions = Map<String, StreamSession>.from(_ms.sessions);
      newSessions[ch] = session;
      final newLoading = Map<String, bool>.from(_ms.loading)..remove(ch);
      emit(_ms.copyWith(sessions: newSessions, loading: newLoading));
      dev.log('[AgoraBloc] Screen share session emitted');
    } catch (e) {
      dev.log('[AgoraBloc] ❌ screen share exception: $e');
      emit(_ms.copyWith(
        loading: {..._ms.loading, ch: false},
        errors: {..._ms.errors, ch: e.toString()},
      ));
    }
  }

  Future<void> _onScreenShareStop(
      AgoraScreenShareStopped event, Emitter<AgoraState> emit) async {
    final ch = '${event.channelName}_screen';
    dev.log('[AgoraBloc] Screen share stop: $ch');
    await _engines[ch]?.stopScreenCapture();
    await _engines[ch]?.leaveChannel();
    await _engines[ch]?.release();
    _engines.remove(ch);

    final newSessions = Map<String, StreamSession>.from(_ms.sessions)
      ..remove(ch);
    emit(_ms.copyWith(sessions: newSessions));
  }
}
