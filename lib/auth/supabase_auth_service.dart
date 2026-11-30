import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../notifications/chat_push.dart';
import '../supabase/supabase_config.dart';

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

  Future<void> signOut() async {
    await ChatPush.forgetDevice();
    await SupabaseConfig.client.auth.signOut();
  }
}
