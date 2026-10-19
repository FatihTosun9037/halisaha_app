import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/data/profile_repository.dart';
import 'package:halisaha_app/data/repository_exception.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('ham Supabase metni kullanıcıya dönmez', () {
    final message = mapPostgrestError(
      const PostgrestException(
        message: 'duplicate key value violates unique constraint',
        code: '23505',
      ),
      'Oyuncular yüklenemedi.',
    );
    expect(message, 'Bu kayda zaten eklendiniz.');

    final fallback = mapPostgrestError(
      const PostgrestException(message: 'JWT expired', code: 'PGRST301'),
      'Oyuncular yüklenemedi.',
    );
    expect(fallback, 'Oturum doğrulanamadı. Lütfen tekrar giriş yapın.');
    expect(fallback.contains('JWT'), isFalse);
  });

  test('bilinmeyen teknik hata kısa Türkçe metne iner', () {
    expect(
      userVisibleError(Exception('column profiles.secret does not exist')),
      genericErrorMessage,
    );
    expect(
      userVisibleError(const AppRepositoryException('Profil yüklenemedi.')),
      'Profil yüklenemedi.',
    );
  });

  test('boş süzgeç sorguya gitmez ve sayfa sınırı korunur', () {
    expect(
      playerListParams(offset: 20, limit: 21, position: '  ', location: ''),
      {
        'page_offset': 20,
        'page_limit': 21,
        'position_query': null,
        'location_query': null,
      },
    );
    expect(
      playerListParams(
        offset: 0,
        limit: 21,
        position: 'Kale',
        location: 'Kampüs',
      ),
      {
        'page_offset': 0,
        'page_limit': 21,
        'position_query': 'Kale',
        'location_query': 'Kampüs',
      },
    );
  });
}
