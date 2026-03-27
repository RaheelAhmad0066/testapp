import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../data/repositories/auth_repository.dart';

part 'auth_event.dart';
part 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _repo;

  // Temporarily store owner credentials during OTP flow — reserved for future use

  AuthBloc({required AuthRepository authRepository})
      : _repo = authRepository,
        super(const AuthInitial()) {
    on<AuthCheckRequested>(_onCheck);
    on<AuthLoginRequested>(_onLogin);
    on<AuthRegisterRequested>(_onRegister);
    on<AuthLogoutRequested>(_onLogout);
    on<AuthGoogleSignInRequested>(_onGoogleSignIn);
    on<AuthAppleSignInRequested>(_onAppleSignIn);
    on<AuthOwnerLoginRequested>(_onOwnerLogin);
    on<AuthOwnerOtpVerified>(_onOwnerOtpVerified);
  }

  Future<void> _onCheck(
      AuthCheckRequested event, Emitter<AuthState> emit) async {
    final user = _repo.currentUser;
    if (user == null) {
      emit(const AuthUnauthenticated());
      return;
    }
    await _emitAuthenticated(user.id, user.email ?? '', emit);
  }

  Future<void> _onLogin(
      AuthLoginRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final error = await _repo.login(event.email, event.password);
    if (error != null) {
      emit(AuthError(error));
      return;
    }
    final user = _repo.currentUser!;
    await _emitAuthenticated(user.id, user.email ?? '', emit);
  }

  Future<void> _onRegister(
      AuthRegisterRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final error =
        await _repo.register(event.name, event.email, event.password);
    if (error != null) {
      emit(AuthError(error));
      return;
    }
    final user = _repo.currentUser!;
    await _emitAuthenticated(user.id, user.email ?? '', emit);
  }

  Future<void> _onLogout(
      AuthLogoutRequested event, Emitter<AuthState> emit) async {
    await _repo.logout();
    emit(const AuthUnauthenticated());
  }

  Future<void> _onGoogleSignIn(
      AuthGoogleSignInRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final error = await _repo.signInWithGoogle();
    if (error != null) {
      emit(AuthError(error));
      return;
    }
    final user = _repo.currentUser!;
    await _emitAuthenticated(user.id, user.email ?? '', emit);
  }

  Future<void> _onAppleSignIn(
      AuthAppleSignInRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final error = await _repo.signInWithApple();
    if (error != null) {
      emit(AuthError(error));
      return;
    }
    final user = _repo.currentUser!;
    await _emitAuthenticated(user.id, user.email ?? '', emit);
  }

  /// Owner step 1 — email+password check, then OTP sent
  Future<void> _onOwnerLogin(
      AuthOwnerLoginRequested event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());

    final error =
        await _repo.ownerLoginStep1(event.email, event.password);
    if (error != null) {
      emit(AuthError(error));
      return;
    }
    emit(AuthOwnerOtpSent(event.email));
  }

  /// Owner step 2 — OTP verified, complete login
  Future<void> _onOwnerOtpVerified(
      AuthOwnerOtpVerified event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    final error = await _repo.ownerVerifyOtp(event.email, event.otp);
    if (error != null) {
      emit(AuthError(error));
      return;
    }
    final user = _repo.currentUser;
    if (user == null) {
      emit(const AuthError('Session error. Please try again.'));
      return;
    }
    await _emitAuthenticated(user.id, user.email ?? '', emit);
  }

  Future<void> _emitAuthenticated(
    String uid,
    String email,
    Emitter<AuthState> emit,
  ) async {
    final data = await _repo.getUserData(uid);
    final role = data?['role'] ?? 'user';
    emit(AuthAuthenticated(uid: uid, email: email, role: role));
  }
}
