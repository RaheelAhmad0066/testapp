part of 'recording_bloc.dart';

abstract class RecordingState extends Equatable {
  const RecordingState();
  @override
  List<Object?> get props => [];
}

class RecordingIdle extends RecordingState {
  const RecordingIdle();
}

class RecordingInProgress extends RecordingState {
  final String userId;
  final DateTime startedAt;
  const RecordingInProgress({required this.userId, required this.startedAt});
  @override
  List<Object?> get props => [userId, startedAt];
}

class RecordingUploading extends RecordingState {
  const RecordingUploading();
}

class RecordingUploadDone extends RecordingState {
  final String downloadUrl;
  const RecordingUploadDone(this.downloadUrl);
  @override
  List<Object?> get props => [downloadUrl];
}

class RecordingError extends RecordingState {
  final Failure failure;
  const RecordingError(this.failure);
  String get message => failure.message;
  @override
  List<Object?> get props => [failure];
}
