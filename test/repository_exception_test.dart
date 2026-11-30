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

  test('sunucu kuralının Türkçe mesajı kullanıcıya ulaşır', () {
    expect(
      mapPostgrestError(
        const PostgrestException(
          message: 'Bu maçta boş yer kalmadı.',
          code: 'P0001',
        ),
        'Maça katılınamadı.',
      ),
      'Bu maçta boş yer kalmadı.',
    );
    expect(
      mapPostgrestError(
        const PostgrestException(
          message: 'new row violates check constraint',
          code: '23514',
        ),
        'Maça katılınamadı.',
      ),
      'Maça katılınamadı.',
    );
  });

  test('form doğrulama mesajı genel metne dönüşmez', () async {
    await expectLater(
      guardRepositoryCall<void>(
        () async => throw ArgumentError('Başlık en az 3 karakter olmalıdır.'),
        'Maç oluşturulamadı.',
      ),
      throwsA(
        isA<AppRepositoryException>().having(
          (e) => e.message,
          'message',
          'Başlık en az 3 karakter olmalıdır.',
        ),
      ),
    );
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
