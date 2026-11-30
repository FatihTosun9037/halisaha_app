import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AppRepositoryException implements Exception {
  const AppRepositoryException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

const connectionErrorMessage = 'Bağlantı kurulamadı. Lütfen tekrar deneyin.';
const genericErrorMessage = 'Bir sorun oluştu. Lütfen tekrar deneyin.';

/// Ekranda gösterilecek kısa Türkçe metin. Ham Supabase metni buradan geçmez.
String userVisibleError(Object error) {
  if (error is AppRepositoryException) return error.message;
  if (error is TimeoutException) return connectionErrorMessage;

  final text = error.toString().trim();
  final typeName = error.runtimeType.toString();
  final looksTechnical =
      text.startsWith(typeName) ||
      text.contains('Exception') ||
      text.contains('Postgrest') ||
      text.contains('AuthApi') ||
      text.contains('ClientException') ||
      text.contains('SocketException');
  if (!looksTechnical && text.isNotEmpty && text.length <= 180) return text;

  _logTechnical(error, StackTrace.current);
  return genericErrorMessage;
}

/// Veritabanı fonksiyonlarımızdaki `raise exception '...'` satırları P0001 koduyla
/// gelir ve metinleri kullanıcı için yazılmış Türkçe cümlelerdir. Yalnızca bu kod
/// ekrana taşınır; Postgres'in kendi hata metinleri yine gizli kalır.
const _serverMessageCode = 'P0001';
const _maxServerMessageLength = 180;

String mapPostgrestError(Object error, String fallback) {
  if (error is TimeoutException) return connectionErrorMessage;
  if (error is ArgumentError) {
    final message = error.message;
    if (message is String && message.trim().isNotEmpty) return message.trim();
    return fallback;
  }
  if (error is PostgrestException && error.code == _serverMessageCode) {
    final message = error.message.trim();
    if (message.isNotEmpty && message.length <= _maxServerMessageLength) {
      return message;
    }
    return fallback;
  }
  if (error is AuthException) {
    return 'Oturum doğrulanamadı. Lütfen tekrar giriş yapın.';
  }
  if (error is PostgrestException && error.code == '23505') {
    return 'Bu kayda zaten eklendiniz.';
  }
  if (error is PostgrestException && error.code == 'PGRST301') {
    return 'Oturum doğrulanamadı. Lütfen tekrar giriş yapın.';
  }
  if (error is PostgrestException && error.code == '42501') {
    return 'Bu işlem için yetkiniz yok.';
  }
  return fallback;
}

void _logTechnical(Object error, StackTrace stackTrace) {
  debugPrint('halisaha.repository: $error');
  debugPrint('$stackTrace');
}

Future<T> guardRepositoryCall<T>(
  Future<T> Function() action,
  String fallback,
) async {
  try {
    return await action();
  } catch (error, stackTrace) {
    if (error is AppRepositoryException) rethrow;
    _logTechnical(error, stackTrace);
    throw AppRepositoryException(mapPostgrestError(error, fallback), error);
  }
}
