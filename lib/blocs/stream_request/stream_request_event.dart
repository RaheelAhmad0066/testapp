part of 'stream_request_bloc.dart';

abstract class StreamRequestEvent extends Equatable {
  const StreamRequestEvent();
  @override
  List<Object?> get props => [];
}

class StreamRequestWatchStarted extends StreamRequestEvent {
  final String uid;
  const StreamRequestWatchStarted(this.uid);
  @override
  List<Object?> get props => [uid];
}

class StreamRequestReceived extends StreamRequestEvent {
  final Map<String, dynamic> request;
  const StreamRequestReceived(this.request);
  @override
  List<Object?> get props => [request];
}

class StreamRequestAccepted extends StreamRequestEvent {
  const StreamRequestAccepted();
}

class StreamRequestDeclined extends StreamRequestEvent {
  const StreamRequestDeclined();
}

class StreamRequestControlsUpdated extends StreamRequestEvent {
  final Map<String, dynamic> request;
  const StreamRequestControlsUpdated(this.request);
  @override
  List<Object?> get props => [request];
}

class StreamRequestEnded extends StreamRequestEvent {
  const StreamRequestEnded();
}
