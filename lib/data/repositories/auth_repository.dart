import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';

class AuthRepository {
  final SupabaseClient _client;

  AuthRepository({required SupabaseClient client}) : _client = client;

  User? get currentUser => _client.auth.currentUser;

  Future<String?> login(String email, String password) async {
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return const AuthFailure('Unexpected error. Try again.').message;
    }
  }

  /// User registration — always role=user, saves name
  Future<String?> register(String name, String email, String password) async {
    try {
      final res = await _client.auth.signUp(
        email: email.trim(),
        password: password,
      );
      if (res.user == null) return 'Registration failed.';

      await _client.from(AppConstants.profilesTable).insert({
        'id': res.user!.id,
        'email': email.trim(),
        'name': name.trim(),
        'role': AppConstants.roleUser,
        'is_recording': false,
      });
      return null;
    } on AuthException catch (e) {
      return e.message;
    } on PostgrestException catch (e) {
      return e.message;
    } catch (_) {
      return const AuthFailure('Registration failed. Try again.').message;
    }
  }

  /// Owner step 1 — verify email+password, then send email OTP
  Future<String?> ownerLoginStep1(String email, String password) async {
    // Verify credentials first
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'Login failed. Try again.';
    }

    // Check role is owner
    final user = _client.auth.currentUser;
    if (user == null) return 'Login failed.';
    final data = await getUserData(user.id);
    if (data?['role'] != AppConstants.roleOwner) {
      await _client.auth.signOut();
      return 'Access denied. Not an owner account.';
    }

    // Sign out temporarily — will re-auth after OTP
    await _client.auth.signOut();

    // Send OTP to owner's email (token-based, not magic link)
    try {
      await _client.auth.signInWithOtp(
        email: email.trim(),
        shouldCreateUser: false,
        emailRedirectTo: '',
      );
      return null;
    } on AuthException catch (e) {
      return 'OTP send failed: ${e.message}';
    } catch (_) {
      return 'Failed to send OTP.';
    }
  }

  /// Owner step 2 — verify email OTP
  Future<String?> ownerVerifyOtp(String email, String otp) async {
    try {
      await _client.auth.verifyOTP(
        email: email,
        token: otp,
        type: OtpType.email,
      );
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return 'OTP verification failed.';
    }
  }

  Future<void> logout() => _client.auth.signOut();

  Future<String?> signInWithGoogle() async {
    if (AppConstants.googleClientId.startsWith('YOUR_') ||
        AppConstants.googleServerClientId.startsWith('YOUR_')) {
      return 'Google Sign-In is not configured yet.';
    }
    try {
      final googleUser = await GoogleSignIn(
        clientId: AppConstants.googleClientId,
        serverClientId: AppConstants.googleServerClientId,
      ).signIn();

      if (googleUser == null) return 'Google sign in cancelled.';

      final googleAuth = await googleUser.authentication;
      final accessToken = googleAuth.accessToken;
      final idToken = googleAuth.idToken;

      if (accessToken == null || idToken == null) {
        return 'Google auth tokens missing.';
      }

      await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: accessToken,
      );

      await _ensureProfile();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> signInWithApple() async {
    try {
      final rawNonce = _generateNonce();
      final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();

      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
        nonce: hashedNonce,
      );

      final idToken = credential.identityToken;
      if (idToken == null) return 'Apple ID token missing.';

      await _client.auth.signInWithIdToken(
        provider: OAuthProvider.apple,
        idToken: idToken,
        nonce: rawNonce,
      );

      await _ensureProfile();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  Future<void> _ensureProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    final existing = await _client
        .from(AppConstants.profilesTable)
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (existing == null) {
      await _client.from(AppConstants.profilesTable).insert({
        'id': user.id,
        'email': user.email ?? '',
        'name': user.userMetadata?['full_name'] ?? '',
        'role': AppConstants.roleUser,
        'is_recording': false,
      });
    }
  }

  String _generateNonce([int length = 32]) {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final random = List.generate(
        length, (_) => chars[DateTime.now().microsecond % chars.length]);
    return random.join();
  }

  Future<Map<String, dynamic>?> getUserData(String uid) async {
    final res = await _client
        .from(AppConstants.profilesTable)
        .select()
        .eq('id', uid)
        .maybeSingle();
    return res;
  }

  Future<void> updateUserField(String uid, Map<String, dynamic> data) async {
    await _client
        .from(AppConstants.profilesTable)
        .update(data)
        .eq('id', uid);
  }
}
