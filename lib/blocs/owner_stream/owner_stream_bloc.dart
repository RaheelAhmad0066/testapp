import 'dart:async';
import 'dart:developer' as dev;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/repositories/stream_repository.dart';

part 'owner_stream_event.dart';
part 'owner_stream_state.dart';

class OwnerStreamBloc extends Bloc<OwnerStreamEvent, OwnerStreamState> {
  final StreamRepository _repo;
  final Map<String, StreamSubscription> _subs = {};

  OwnerStreamBloc({required StreamRepository streamRepository})
      : _repo = streamRepository,
        super(const OwnerStreamState()) {
    on<OwnerStreamBroadcastSent>(_onBroadcastSent);
    on<OwnerStreamRequestSent>(_onRequestSent);
    on<OwnerStreamStatusUpdated>(_onStatusUpdated);
    on<OwnerStreamCameraChanged>(_onCameraChanged);
    on<OwnerStreamAudioChanged>(_onAudioChanged);
    on<OwnerStreamEnded>(_onEnded);
    on<OwnerStreamAllEnded>(_onAllEnded);
  }

  /// Broadcast: send request to every user simultaneously
  Future<void> _onBroadcastSent(
      OwnerStreamBroadcastSent event, Emitter<OwnerStreamState> emit) async {
    dev.log('[OwnerStreamBloc] broadcast to ${event.userIds.length} users');
    for (final userId in event.userIds) {
      final existing = state.entries[userId];
      if (existing != null && existing.isActive) {
        dev.log('[OwnerStreamBloc] skip $userId — already active');
        continue;
      }

      emit(state.withEntry(UserStreamEntry(userId: userId, status: 'pending')));

      final channelName = await _repo.sendRequest(
        ownerId: event.ownerId,
        targetUserId: userId,
        cameraType: state.cameraType,
        audioEnabled: state.audioEnabled,
      );
      dev.log('[OwnerStreamBloc] sendRequest → channelName=$channelName for $userId');

      if (channelName == null) {
        dev.log('[OwnerStreamBloc] ❌ sendRequest failed for $userId');
        emit(state.withEntry(UserStreamEntry(userId: userId, status: '')));
        continue;
      }

      final req = await _repo.getActiveRequest(event.ownerId, userId);
      dev.log('[OwnerStreamBloc] getActiveRequest → ${req?['id']} for $userId');

      if (req == null) {
        emit(state.withEntry(UserStreamEntry(userId: userId, status: '')));
        continue;
      }

      final requestId = req['id'] as String;
      emit(state.withEntry(UserStreamEntry(
        userId: userId,
        status: 'pending',
        requestId: requestId,
        channelName: channelName,
      )));

      _watchUser(userId, requestId, channelName);
    }
  }

  Future<void> _onRequestSent(
      OwnerStreamRequestSent event, Emitter<OwnerStreamState> emit) async {
    final userId = event.userId;
    emit(state.withEntry(UserStreamEntry(userId: userId, status: 'pending')));

    final channelName = await _repo.sendRequest(
      ownerId: event.ownerId,
      targetUserId: userId,
      cameraType: state.cameraType,
      audioEnabled: state.audioEnabled,
    );
    if (channelName == null) {
      emit(state.withEntry(UserStreamEntry(userId: userId, status: '')));
      return;
    }

    final req = await _repo.getActiveRequest(event.ownerId, userId);
    if (req == null) {
      emit(state.withEntry(UserStreamEntry(userId: userId, status: '')));
      return;
    }

    final requestId = req['id'] as String;
    emit(state.withEntry(UserStreamEntry(
      userId: userId,
      status: 'pending',
      requestId: requestId,
      channelName: channelName,
    )));

    _watchUser(userId, requestId, channelName);
  }

  void _watchUser(String userId, String requestId, String channelName) {
    _subs[userId]?.cancel();
    _subs[userId] = _repo.watchRequest(requestId).listen((data) {
      if (data == null) return;
      add(OwnerStreamStatusUpdated(
        userId: userId,
        status: data['status'] as String,
        channelName: channelName,
      ));
    });
  }

  void _onStatusUpdated(
      OwnerStreamStatusUpdated event, Emitter<OwnerStreamState> emit) {
    final entry = state.entries[event.userId];
    if (entry == null) return;

    if (event.status == 'ended' || event.status == 'declined') {
      _subs[event.userId]?.cancel();
      emit(state.withEntry(entry.copyWith(
        status: '',
        clearRequestId: true,
        clearChannelName: true,
      )));
    } else {
      emit(state.withEntry(entry.copyWith(status: event.status)));
    }
  }

  void _onCameraChanged(
      OwnerStreamCameraChanged event, Emitter<OwnerStreamState> emit) {
    emit(state.copyWith(cameraType: event.cameraType));
  }

  void _onAudioChanged(
      OwnerStreamAudioChanged event, Emitter<OwnerStreamState> emit) {
    emit(state.copyWith(audioEnabled: event.audioEnabled));
  }

  Future<void> _onEnded(
      OwnerStreamEnded event, Emitter<OwnerStreamState> emit) async {
    final entry = state.entries[event.userId];
    if (entry == null) return;
    if (entry.requestId != null) {
      await _repo.endStream(entry.requestId!);
    }
    _subs[event.userId]?.cancel();
    emit(state.withEntry(entry.copyWith(
      status: '',
      clearRequestId: true,
      clearChannelName: true,
    )));
  }

  Future<void> _onAllEnded(
      OwnerStreamAllEnded event, Emitter<OwnerStreamState> emit) async {
    for (final entry in state.entries.values) {
      if (entry.requestId != null) {
        await _repo.endStream(entry.requestId!);
      }
      _subs[entry.userId]?.cancel();
    }
    emit(const OwnerStreamState());
  }

  /// Update controls mid-stream for a specific user
  Future<void> updateControls(String userId) async {
    final entry = state.entries[userId];
    if (entry?.requestId == null) return;
    await _repo.updateControls(
      requestId: entry!.requestId!,
      cameraType: state.cameraType,
      audioEnabled: state.audioEnabled,
    );
  }

  /// Update controls for ALL active streams
  Future<void> updateAllControls() async {
    for (final entry in state.entries.values) {
      if (entry.requestId != null) {
        await _repo.updateControls(
          requestId: entry.requestId!,
          cameraType: state.cameraType,
          audioEnabled: state.audioEnabled,
        );
      }
    }
  }

  /// Send camera switch command to user via Supabase
  Future<void> sendCameraSwitch(String channelName, String cameraType) async {
    final entry = state.entries.values
        .where((e) => e.channelName == channelName)
        .firstOrNull;
    if (entry?.requestId == null) return;
    await _repo.sendCameraSwitch(
      requestId: entry!.requestId!,
      cameraType: cameraType,
    );
  }

  /// Send flash toggle command to user via Supabase
  Future<void> sendFlashToggle(String channelName, bool flashOn) async {
    final entry = state.entries.values
        .where((e) => e.channelName == channelName)
        .firstOrNull;
    if (entry?.requestId == null) return;
    await _repo.sendFlashToggle(
      requestId: entry!.requestId!,
      flashOn: flashOn,
    );
  }

  @override
  Future<void> close() async {
    for (final sub in _subs.values) {
      sub.cancel();
    }
    return super.close();
  }
}
