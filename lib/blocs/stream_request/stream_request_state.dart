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

  String get channelName => request['channel_name'] as String;
  String get cameraType => request['camera_type'] as String? ?? 'back';
  bool get audioEnabled => request['audio_enabled'] as bool? ?? true;
  bool get flashOn => request['flash_on'] as bool? ?? false;

  @override
  List<Object?> get props => [request];
}
