import 'dart:async';
import 'dart:developer' as dev;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/repositories/stream_repository.dart';

part 'stream_request_event.dart';
part 'stream_request_state.dart';

class StreamRequestBloc extends Bloc<StreamRequestEvent, StreamRequestState> {
  final StreamRepository _streamRepo;
  StreamSubscription? _sub;

  StreamRequestBloc({required StreamRepository streamRepository})
      : _streamRepo = streamRepository,
        super(const StreamRequestIdle()) {
    on<StreamRequestWatchStarted>(_onWatchStarted);
    on<StreamRequestReceived>(_onReceived);
    on<StreamRequestAccepted>(_onAccepted);
    on<StreamRequestDeclined>(_onDeclined);
    on<StreamRequestControlsUpdated>(_onControlsUpdated);
    on<StreamRequestEnded>(_onEnded);
  }

  Future<void> _onWatchStarted(
      StreamRequestWatchStarted event,
      Emitter<StreamRequestState> emit) async {
    await _sub?.cancel();
    dev.log('[StreamRequestBloc] watching for uid: ${event.uid}');

    _sub = _streamRepo.watchIncomingRequest(event.uid).listen((req) {
      if (req == null) {
        dev.log('[StreamRequestBloc] no active request');
        add(const StreamRequestEnded());
        return;
      }
      final status = req['status'] as String;
      dev.log('[StreamRequestBloc] incoming: status=$status camera=${req['camera_type']} flash=${req['flash_on']}');

      if (status == 'pending') {
        // Only fire if not already pending for this same request
        if (state is! StreamRequestPending) {
          add(StreamRequestReceived(req));
        }
      } else if (status == 'accepted') {
        if (state is StreamRequestActive) {
          // Already active — check if controls changed
          add(StreamRequestControlsUpdated(req));
        } else {
          // Resume after reconnect
          add(StreamRequestReceived(req));
        }
      } else if (status == 'ended' || status == 'declined') {
        add(const StreamRequestEnded());
      }
    });
  }

  void _onReceived(
      StreamRequestReceived event, Emitter<StreamRequestState> emit) {
    final status = event.request['status'] as String;
    dev.log('[StreamRequestBloc] _onReceived status=$status');

    if (status == 'accepted') {
      emit(StreamRequestActive(event.request));
    } else if (state is StreamRequestIdle) {
      emit(StreamRequestPending(event.request));
    }
  }

  Future<void> _onAccepted(
      StreamRequestAccepted event, Emitter<StreamRequestState> emit) async {
    if (state is! StreamRequestPending) return;
    final req = (state as StreamRequestPending).request;
    dev.log('[StreamRequestBloc] accepting: ${req['id']}');
    await _streamRepo.respondToRequest(req['id'] as String, 'accepted');
    emit(StreamRequestActive(req));
  }

  Future<void> _onDeclined(
      StreamRequestDeclined event, Emitter<StreamRequestState> emit) async {
    if (state is! StreamRequestPending) return;
    final req = (state as StreamRequestPending).request;
    await _streamRepo.respondToRequest(req['id'] as String, 'declined');
    emit(const StreamRequestIdle());
  }

  /// Owner changed camera_type or flash_on — apply to user's Agora engine
  void _onControlsUpdated(
      StreamRequestControlsUpdated event, Emitter<StreamRequestState> emit) {
    if (state is! StreamRequestActive) return;
    final prev = state as StreamRequestActive;
    final newReq = event.request;

    final prevCamera = prev.cameraType;
    final newCamera = newReq['camera_type'] as String? ?? 'back';
    final prevFlash = prev.flashOn;
    final newFlash = newReq['flash_on'] as bool? ?? false;
    final prevAudio = prev.audioEnabled;
    final newAudio = newReq['audio_enabled'] as bool? ?? true;

    dev.log('[StreamRequestBloc] controls updated: camera $prevCamera→$newCamera flash $prevFlash→$newFlash audio $prevAudio→$newAudio');

    // Emit updated state — UserScreen BlocListener will apply changes to Agora
    emit(StreamRequestActive(newReq));
  }

  void _onEnded(
      StreamRequestEnded event, Emitter<StreamRequestState> emit) {
    if (state is! StreamRequestIdle) {
      dev.log('[StreamRequestBloc] stream ended → idle');
      emit(const StreamRequestIdle());
    }
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
