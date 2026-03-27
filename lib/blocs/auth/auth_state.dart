part of 'auth_bloc.dart';

abstract class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {
  const AuthInitial();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class AuthAuthenticated extends AuthState {
  final String uid;
  final String email;
  final String role;
  const AuthAuthenticated(
      {required this.uid, required this.email, required this.role});
  @override
  List<Object?> get props => [uid, email, role];
}

class AuthUnauthenticated extends AuthState {
  const AuthUnauthenticated();
}

class AuthError extends AuthState {
  final String message;
  const AuthError(this.message);
  @override
  List<Object?> get props => [message];
}

// Owner passed email+password check — waiting for OTP
class AuthOwnerOtpSent extends AuthState {
  final String email; // OTP sent to this email
  const AuthOwnerOtpSent(this.email);
  @override
  List<Object?> get props => [email];
}
