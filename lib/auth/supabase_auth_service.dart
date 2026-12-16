import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../notifications/chat_push.dart';
import '../supabase/supabase_config.dart';
import '../utils/credentials.dart';

class SupabaseAuthService {
  const SupabaseAuthService();

  Future<void> signInWithGoogle() async {
    final redirectUri = SupabaseConfig.redirectUri;
    if (!kIsWeb &&
        !SupabaseConfig.isValidRedirectUrl(SupabaseConfig.redirectUrl)) {
      throw StateError(
        'Google OAuth dönüş adresi geçersiz: ${SupabaseConfig.redirectUrl}',
      );
    }

    developer.log(
      'Google OAuth başlatılıyor. redirectTo=${redirectUri.toString()}',
      name: 'halisaha.auth',
    );

    try {
      if (kIsWeb) {
        final launched = await SupabaseConfig.client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: redirectUri.toString(),
          authScreenLaunchMode: LaunchMode.platformDefault,
        );
        if (!launched) {
          throw StateError('OAuth tarayıcısı açılamadı.');
        }
        return;
      }
      if (_usesDismissibleAuthTab) {
        await _signInWithDismissibleTab(redirectUri);
      } else {
        final launched = await SupabaseConfig.client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: redirectUri.toString(),
          authScreenLaunchMode: LaunchMode.externalApplication,
        );
        if (!launched) {
          throw StateError('OAuth tarayıcısı açılamadı.');
        }
        developer.log(
          'Google OAuth tarayıcıda açıldı; callback bekleniyor.',
          name: 'halisaha.auth',
        );
      }
    } on PlatformException catch (error, stackTrace) {
      if (error.code == 'CANCELED') return;
      developer.log(
        'Google OAuth başlatılamadı: $error',
        name: 'halisaha.auth',
        error: error,
        stackTrace: stackTrace,
        level: 1000,
      );
      rethrow;
    } catch (error, stackTrace) {
      developer.log(
        'Google OAuth başlatılamadı: $error',
        name: 'halisaha.auth',
        error: error,
        stackTrace: stackTrace,
        level: 1000,
      );
      rethrow;
    }
  }

  /// Android'de Supabase, Google girişini dış tarayıcıya zorlar ve o sekme
  /// kapanmaz. Auth Tab dönüş adresini alınca kendini kapatır.
  bool get _usesDismissibleAuthTab =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _signInWithDismissibleTab(Uri redirectUri) async {
    final response = await SupabaseConfig.client.auth.getOAuthSignInUrl(
      provider: OAuthProvider.google,
      redirectTo: redirectUri.toString(),
    );
    final callbackUrl = await FlutterWebAuth2.authenticate(
      url: response.url,
      callbackUrlScheme: redirectUri.scheme,
    );
    await SupabaseConfig.client.auth.getSessionFromUrl(Uri.parse(callbackUrl));
  }

  /// E-posta ya da kullanıcı adıyla şifreli giriş. Kullanıcı adı,
  /// `username-login` Edge Function'ında sunucu tarafında e-postaya çevrilir.
  Future<void> signInWithPassword({
    required String identifier,
    required String password,
  }) async {
    final auth = SupabaseConfig.client.auth;
    try {
      if (looksLikeEmail(identifier)) {
        await auth.signInWithPassword(
          email: identifier.trim(),
          password: password,
        );
        return;
      }
      final response = await SupabaseConfig.client.functions.invoke(
        'username-login',
        body: {
          'username': normalizeUsername(identifier),
          'password': password,
        },
      );
      final data = response.data;
      final refresh = data is Map ? data['refresh_token'] as String? : null;
      if (refresh == null) throw const AuthFailure(AuthFailure.invalidLogin);
      await auth.setSession(refresh);
    } on FunctionException catch (error) {
      final code = error.details is Map
          ? (error.details as Map)['error'] as String?
          : null;
      throw AuthFailure(switch (code) {
        'email_not_confirmed' => AuthFailure.emailNotConfirmed,
        'rate_limited' => AuthFailure.rateLimited,
        'invalid_credentials' => AuthFailure.invalidLogin,
        _ => 'Giriş şu an yapılamıyor. Biraz sonra tekrar dene.',
      });
    } on AuthException catch (error) {
      throw AuthFailure.fromAuth(error);
    }
  }

  /// Yeni hesap. E-posta doğrulaması açıksa oturum dönmez; o zaman `false`
  /// döner ve kullanıcıdan gelen kutusunu kontrol etmesi istenir.
  Future<bool> signUp({
    required String email,
    required String password,
    required String username,
    required String displayName,
  }) async {
    try {
      final response = await SupabaseConfig.client.auth.signUp(
        email: email.trim(),
        password: password,
        emailRedirectTo: SupabaseConfig.redirectUri.toString(),
        data: {
          'username': normalizeUsername(username),
          'full_name': displayName.trim(),
        },
      );
      return response.session != null;
    } on AuthException catch (error) {
      throw AuthFailure.fromAuth(error);
    }
  }

  /// Kullanıcı adı boş mu? Ağ hatasında `null` döner (bilinmiyor).
  Future<bool?> isUsernameAvailable(String username) async {
    try {
      final result = await SupabaseConfig.client.rpc(
        'is_username_available',
        params: {'p_username': normalizeUsername(username)},
      );
      return result is bool ? result : null;
    } catch (_) {
      return null;
    }
  }

  /// Şifre sıfırlama bağlantısı gönderir. E-posta kayıtlı olmasa da hata
  /// vermez; böylece hangi adresin kayıtlı olduğu anlaşılmaz.
  Future<void> sendPasswordReset(String email) async {
    try {
      await SupabaseConfig.client.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: SupabaseConfig.redirectUri.toString(),
      );
    } on AuthException catch (error) {
      if (error.statusCode == '429') {
        throw const AuthFailure(AuthFailure.rateLimited);
      }
    }
  }

  /// Sıfırlama bağlantısıyla açılan oturumda yeni şifreyi kaydeder.
  Future<void> updatePassword(String password) async {
    try {
      await SupabaseConfig.client.auth.updateUser(
        UserAttributes(password: password),
      );
    } on AuthException catch (error) {
      throw AuthFailure.fromAuth(error);
    }
  }

  Future<void> signOut() async {
    await ChatPush.forgetDevice();
    await SupabaseConfig.client.auth.signOut();
  }
}

/// Kullanıcıya gösterilecek, Türkçe giriş hatası.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  factory AuthFailure.fromAuth(AuthException error) {
    final code = error.code ?? '';
    final text = error.message.toLowerCase();
    if (code == 'invalid_credentials' || text.contains('invalid login')) {
      return const AuthFailure(invalidLogin);
    }
    if (code == 'email_not_confirmed' || text.contains('not confirmed')) {
      return const AuthFailure(emailNotConfirmed);
    }
    if (code == 'user_already_exists' || text.contains('already registered')) {
      return const AuthFailure('Bu e-postayla zaten bir hesap var. Giriş yap.');
    }
    if (code == 'weak_password') {
      return const AuthFailure('Şifre çok zayıf. Daha uzun bir şifre seç.');
    }
    if (code == 'same_password') {
      return const AuthFailure('Yeni şifre eskisiyle aynı olamaz.');
    }
    if (error.statusCode == '429' || code.contains('rate_limit')) {
      return const AuthFailure(rateLimited);
    }
    // Kullanıcı adı yarış durumunda başkası tarafından alındıysa ya da
    // kurala uymuyorsa profil tetikleyicisi kaydı reddeder.
    if (text.contains('database error saving new user')) {
      return const AuthFailure(
        'Bu kullanıcı adı alınamadı. Başka bir ad dene.',
      );
    }
    return const AuthFailure('İşlem tamamlanamadı. Biraz sonra tekrar dene.');
  }

  static const invalidLogin = 'E-posta, kullanıcı adı ya da şifre hatalı.';
  static const emailNotConfirmed =
      'Önce e-postana gelen doğrulama bağlantısına tıkla.';
  static const rateLimited =
      'Çok fazla deneme yapıldı. Birkaç dakika sonra tekrar dene.';

  final String message;

  @override
  String toString() => message;
}
