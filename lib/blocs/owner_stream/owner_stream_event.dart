part of 'owner_stream_bloc.dart';

abstract class OwnerStreamEvent extends Equatable {
  const OwnerStreamEvent();
  @override
  List<Object?> get props => [];
}

/// Send request to ALL users at once
class OwnerStreamBroadcastSent extends OwnerStreamEvent {
  final String ownerId;
  final List<String> userIds;
  const OwnerStreamBroadcastSent({
    required this.ownerId,
    required this.userIds,
  });
  @override
  List<Object?> get props => [ownerId, userIds];
}

/// Single user request (kept for backward compat)
class OwnerStreamRequestSent extends OwnerStreamEvent {
  final String ownerId;
  final String userId;
  const OwnerStreamRequestSent({required this.ownerId, required this.userId});
  @override
  List<Object?> get props => [ownerId, userId];
}

class OwnerStreamStatusUpdated extends OwnerStreamEvent {
  final String userId;
  final String status;
  final String channelName;
  const OwnerStreamStatusUpdated({
    required this.userId,
    required this.status,
    required this.channelName,
  });
  @override
  List<Object?> get props => [userId, status, channelName];
}

/// Global camera toggle (applies to all future/current requests)
class OwnerStreamCameraChanged extends OwnerStreamEvent {
  final String cameraType;
  const OwnerStreamCameraChanged(this.cameraType);
  @override
  List<Object?> get props => [cameraType];
}

/// Global audio toggle
class OwnerStreamAudioChanged extends OwnerStreamEvent {
  final bool audioEnabled;
  const OwnerStreamAudioChanged(this.audioEnabled);
  @override
  List<Object?> get props => [audioEnabled];
}

class OwnerStreamEnded extends OwnerStreamEvent {
  final String userId;
  const OwnerStreamEnded(this.userId);
  @override
  List<Object?> get props => [userId];
}

class OwnerStreamAllEnded extends OwnerStreamEvent {
  const OwnerStreamAllEnded();
}
