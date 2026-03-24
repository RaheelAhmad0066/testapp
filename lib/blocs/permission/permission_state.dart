part of 'permission_bloc.dart';

abstract class PermissionState extends Equatable {
  const PermissionState();
  @override
  List<Object?> get props => [];
}

class PermissionInitial extends PermissionState {
  const PermissionInitial();
}

class PermissionLoading extends PermissionState {
  const PermissionLoading();
}

class PermissionUpdated extends PermissionState {
  final Map<String, bool> permissions;
  const PermissionUpdated(this.permissions);

  bool get allGranted => permissions.values.every((v) => v);

  @override
  List<Object?> get props => [permissions];
}
