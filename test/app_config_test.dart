import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/supabase/supabase_config.dart';

void main() {
  group('SupabaseConfig', () {
    test('redirect URL doğrulamasını düzgün yapar', () {
      expect(
        SupabaseConfig.isValidRedirectUrl(
          'io.supabase.halisaha://login-callback/',
        ),
        isTrue,
      );
      expect(
        SupabaseConfig.isValidRedirectUrl('https://example.com/callback'),
        isFalse,
      );
      expect(SupabaseConfig.isValidRedirectUrl('invalid-url'), isFalse);
    });

    test('masaüstünde OAuth dönüşü uygulama şemasını kullanır', () {
      expect(
        SupabaseConfig.oauthRedirectUrl,
        'io.supabase.halisaha://login-callback/',
      );
    });

    test('varsayılan konfigurasyon bilgilerini döndürür', () {
      expect(
        SupabaseConfig.defaultUrl,
        'https://fhmbtbtispfxwbqgxcqp.supabase.co',
      );
      expect(
        SupabaseConfig.defaultRedirectUrl,
        'io.supabase.halisaha://login-callback/',
      );
    });
  });
}
