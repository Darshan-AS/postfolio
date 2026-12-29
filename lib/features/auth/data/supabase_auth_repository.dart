import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;
import 'package:postfolio/features/auth/domain/auth_user.dart';
import 'package:postfolio/core/utils/result.dart';
import 'package:postfolio/core/utils/supabase_repository_support.dart';
import 'package:postfolio/core/env/env.dart';
import 'package:postfolio/features/auth/data/auth_repository.dart';
import 'package:postfolio/i18n/strings.g.dart';

class SupabaseAuthRepository implements AuthRepository {
  final SupabaseClient _supabaseClient;
  final GoogleSignIn _googleSignIn;
  final String? _googleWebClientId;

  SupabaseAuthRepository({
    required this._supabaseClient,
    required this._googleSignIn,
    this._googleWebClientId,
  });

  static AuthUser _mapUser(User user) => AuthUser(
    id: user.id,
    email: user.email,
    displayName: user.userMetadata?['full_name'] as String?,
    photoUrl: user.userMetadata?['avatar_url'] as String?,
  );

  @override
  AuthUser? get currentUser {
    final user =
        _supabaseClient.auth.currentSession?.user ??
        _supabaseClient.auth.currentUser;
    return user == null ? null : _mapUser(user);
  }

  @override
  Stream<AuthUser?> get authStateChanges {
    return _supabaseClient.auth.onAuthStateChange.map((event) {
      final session = event.session;
      if (session == null) return null;
      return _mapUser(session.user);
    });
  }

  @override
  Future<Result<AuthUser, String>> signInWithGoogle() {
    return guardSupabaseResult(() async {
      if (kIsWeb) {
        // Dynamically redirect to the current web origin's /login route
        // This supports local dev (http://localhost:3000), staging, and
        // production (https://postfolio.darshanas.dev) without hardcoding.
        final redirectTo = '${Uri.base.origin}/login';

        final success = await _supabaseClient.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: redirectTo,
        );
        if (!success) {
          return Failure(t.errors.googleSignInWebInitFailed);
        }
        // The browser will redirect away. If we reach here on desktop/web,
        // we can just wait for the auth stream to emit the user, so we don't
        // prematurely return anything that might stop a loading indicator.
        await Future.pause(const Duration(hours: 1));
        return Failure(t.errors.googleSignInRedirecting);
      }

      final webClientId = (_googleWebClientId ?? Env.googleWebClientId).trim();
      if (webClientId.isEmpty) {
        debugPrint(
          'Postfolio auth misconfiguration: GOOGLE_WEB_CLIENT_ID is empty. '
          'Pass --dart-define-from-file=config/<env>.json with GOOGLE_WEB_CLIENT_ID set.',
        );
        throw UnsupportedError(
          'Missing GOOGLE_WEB_CLIENT_ID in build configuration.',
        );
      }

      // Ensure GoogleSignIn is initialized with the Web Client ID
      await _googleSignIn.initialize(serverClientId: webClientId);

      final googleUser = await _googleSignIn.authenticate();

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final idToken = googleAuth.idToken;

      if (idToken == null) {
        return Failure(t.errors.googleSignInNoIdToken);
      }

      String? accessToken;
      try {
        final scopesClient = await googleUser.authorizationClient
            .authorizationForScopes([]);
        accessToken = scopesClient?.accessToken;
      } catch (_) {}

      final AuthResponse response = await _supabaseClient.auth
          .signInWithIdToken(
            provider: OAuthProvider.google,
            idToken: idToken,
            accessToken: accessToken,
          );

      final user = response.user;
      if (user == null) {
        return Failure(t.errors.authNullUser);
      }

      return Success(_mapUser(user));
    }, fallback: t.errors.googleSignInFailed);
  }

  @override
  Future<Result<AuthUser, String>> signInWithPassword({
    required String email,
    required String password,
  }) {
    return guardSupabaseResult(() async {
      final response = await _supabaseClient.auth.signInWithPassword(
        email: email,
        password: password,
      );
      final user = response.user;
      if (user == null) {
        return Failure(t.errors.authNullUser);
      }
      return Success(_mapUser(user));
    }, fallback: t.errors.signInFailed);
  }

  @override
  Future<Result<void, String>> signOut() {
    return guardSupabaseCall(() async {
      if (!kIsWeb) {
        await _googleSignIn.signOut();
      }
      await _supabaseClient.auth.signOut();
    }, fallback: t.errors.signOutFailed);
  }
}
