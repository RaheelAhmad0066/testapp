part of 'auth_bloc.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

class AuthCheckRequested extends AuthEvent {
  const AuthCheckRequested();
}

class AuthLoginRequested extends AuthEvent {
  final String email;
  final String password;
  const AuthLoginRequested(this.email, this.password);
  @override
  List<Object?> get props => [email, password];
}

// User registration — always role=user, includes name
class AuthRegisterRequested extends AuthEvent {
  final String name;
  final String email;
  final String password;
  const AuthRegisterRequested(this.name, this.email, this.password);
  @override
  List<Object?> get props => [name, email, password];
}

class AuthLogoutRequested extends AuthEvent {
  const AuthLogoutRequested();
}

class AuthGoogleSignInRequested extends AuthEvent {
  const AuthGoogleSignInRequested();
}

class AuthAppleSignInRequested extends AuthEvent {
  const AuthAppleSignInRequested();
}

// Owner login — step 1: verify email+password, then send OTP
class AuthOwnerLoginRequested extends AuthEvent {
  final String email;
  final String password;
  const AuthOwnerLoginRequested(this.email, this.password);
  @override
  List<Object?> get props => [email, password];
}

// Owner login — step 2: verify OTP
class AuthOwnerOtpVerified extends AuthEvent {
  final String email;
  final String otp;
  const AuthOwnerOtpVerified(this.email, this.otp);
  @override
  List<Object?> get props => [email, otp];
}
