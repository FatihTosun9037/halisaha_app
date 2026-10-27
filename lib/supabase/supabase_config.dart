import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseConfig {
  static const defaultUrl = 'https://fhmbtbtispfxwbqgxcqp.supabase.co';
  static const defaultPublishableKey =
      'sb_publishable_0NWs5Mv4izbX5twTagpZtw_Y7vGcY4d';
  static const defaultRedirectUrl = 'io.supabase.halisaha://login-callback/';

  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: defaultUrl,
  );
  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: defaultPublishableKey,
  );
  static const redirectUrl = String.fromEnvironment(
    'SUPABASE_REDIRECT_URL',
    defaultValue: defaultRedirectUrl,
  );

  static bool isValidRedirectUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || uri.scheme.isEmpty || uri.host.isEmpty) {
      return false;
    }

    return uri.scheme == 'io.supabase.halisaha' && uri.host == 'login-callback';
  }

  static Uri get redirectUri => Uri.parse(oauthRedirectUrl);

  /// Telefonda uygulama şeması, Chrome'da açık olan sayfanın adresi.
  static String get oauthRedirectUrl {
    if (kIsWeb) {
      final base = Uri.base;
      return Uri(
        scheme: base.scheme,
        host: base.host,
        port: base.hasPort ? base.port : null,
        path: '/',
      ).toString();
    }
    return redirectUrl.trim();
  }

  static bool get isConfigured =>
      url.trim().isNotEmpty && publishableKey.trim().isNotEmpty;

  static Future<void> initialize() async {
    final resolvedUrl = url.trim();
    final resolvedPublishableKey = publishableKey.trim();
    final resolvedRedirectUrl = redirectUrl.trim();

    if (resolvedUrl.isEmpty && resolvedPublishableKey.isEmpty) return;
    if (!isConfigured) {
      throw StateError(
        'SUPABASE_URL ve SUPABASE_PUBLISHABLE_KEY birlikte tanımlanmalıdır.',
      );
    }
    if (!isValidRedirectUrl(resolvedRedirectUrl)) {
      throw StateError(
        'Google OAuth dönüş adresi geçersiz: $resolvedRedirectUrl',
      );
    }

    await Supabase.initialize(
      url: resolvedUrl,
      publishableKey: resolvedPublishableKey,
      authOptions: const FlutterAuthClientOptions(detectSessionInUri: true),
    );
  }

  static SupabaseClient get client {
    if (!isConfigured) {
      throw StateError(
        'Supabase yapılandırılmamış. SUPABASE_URL ve SUPABASE_PUBLISHABLE_KEY değerlerini verin.',
      );
    }

    return Supabase.instance.client;
  }
}
