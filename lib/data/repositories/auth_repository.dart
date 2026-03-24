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

  /// Returns error message or null on success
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

  Future<String?> register(String email, String password, String role) async {
    try {
      final res = await _client.auth.signUp(
        email: email.trim(),
        password: password,
      );
      if (res.user == null) return 'Registration failed.';

      // Save profile with role
      await _client.from(AppConstants.profilesTable).insert({
        'id': res.user!.id,
        'email': email.trim(),
        'role': role,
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

  Future<void> logout() => _client.auth.signOut();

  /// Google Sign-In → Supabase
  Future<String?> signInWithGoogle() async {
    // Guard: client IDs not yet configured
    if (AppConstants.googleClientId.startsWith('YOUR_') ||
        AppConstants.googleServerClientId.startsWith('YOUR_')) {
      return 'Google Sign-In is not configured yet.\n'
          'Add your Client IDs in app_constants.dart.';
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

  /// Apple Sign-In → Supabase
  Future<String?> signInWithApple() async {
    try {
      final rawNonce = _generateNonce();
      final hashedNonce =
          sha256.convert(utf8.encode(rawNonce)).toString();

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

  /// Make sure profile row exists after social login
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
