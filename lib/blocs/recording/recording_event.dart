part of 'recording_bloc.dart';

abstract class RecordingEvent extends Equatable {
  const RecordingEvent();
  @override
  List<Object?> get props => [];
}

class RecordingStarted extends RecordingEvent {
  final String userId;
  const RecordingStarted(this.userId);
  @override
  List<Object?> get props => [userId];
}

class RecordingStopped extends RecordingEvent {
  const RecordingStopped();
}

class RecordingUploaded extends RecordingEvent {
  final String filePath;
  final String userId;
  const RecordingUploaded(this.filePath, this.userId);
  @override
  List<Object?> get props => [filePath, userId];
}
