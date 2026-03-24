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
      dev.log('[StreamRequestBloc] incoming status: $status | id: ${req['id']}');

      if (status == 'pending') {
        add(StreamRequestReceived(req));
      } else if (status == 'accepted') {
        // Resume active stream (e.g. app restart or reconnect)
        add(StreamRequestReceived(req));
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
      // Already accepted (e.g. reconnect) — go straight to active
      emit(StreamRequestActive(event.request));
    } else if (state is StreamRequestIdle) {
      emit(StreamRequestPending(event.request));
    }
    // If already pending/active, ignore duplicate events
  }

  Future<void> _onAccepted(
      StreamRequestAccepted event, Emitter<StreamRequestState> emit) async {
    if (state is! StreamRequestPending) return;
    final req = (state as StreamRequestPending).request;
    dev.log('[StreamRequestBloc] accepting request: ${req['id']}');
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
