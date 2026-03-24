part of 'stream_request_bloc.dart';

abstract class StreamRequestState extends Equatable {
  const StreamRequestState();
  @override
  List<Object?> get props => [];
}

class StreamRequestIdle extends StreamRequestState {
  const StreamRequestIdle();
}

class StreamRequestPending extends StreamRequestState {
  final Map<String, dynamic> request;
  const StreamRequestPending(this.request);
  @override
  List<Object?> get props => [request];
}

class StreamRequestActive extends StreamRequestState {
  final Map<String, dynamic> request;
  const StreamRequestActive(this.request);
  @override
  List<Object?> get props => [request];
}
