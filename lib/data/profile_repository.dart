import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/player_position.dart';
import '../models/player_profile.dart';
import '../models/rateable_match.dart';
import '../utils/phone_number.dart';
import 'list_page.dart';
import 'repository_exception.dart';

class ProfileRepository {
  ProfileRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String? get currentUserId => _client.auth.currentUser?.id;

  Future<PlayerProfile?> fetchCurrent() async {
    final userId = currentUserId;
    if (userId == null) return null;
    final profile = await fetchById(userId) ?? await _restoreCurrentProfile();

    return guardRepositoryCall(() async {
      final contact = await _client
          .from('profile_contacts')
          .select('phone_number, visibility')
          .eq('user_id', userId)
          .maybeSingle();
      return profile.copyWith(
        phoneNumber: contact?['phone_number'] as String?,
        phoneVisibility: contact?['visibility'] as String? ?? 'match',
      );
    }, 'Telefon bilgisi yüklenemedi.');
  }

  Future<PlayerProfile> _restoreCurrentProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AppRepositoryException('Oturum bulunamadı.');
    }

    final emailName = user.email?.split('@').first;
    final candidates = [
      user.userMetadata?['full_name']?.toString(),
      user.userMetadata?['name']?.toString(),
      emailName,
    ];
    final profileName = candidates
        .map((name) => name?.trim())
        .whereType<String>()
        .firstWhere((name) => name.length >= 2, orElse: () => 'Oyuncu');
    final displayName = profileName.length > 80
        ? profileName.substring(0, 80)
        : profileName;

    return guardRepositoryCall(() async {
      await _client.from('profiles').insert({
        'id': user.id,
        'display_name': displayName,
        'avatar_url': user.userMetadata?['avatar_url']?.toString(),
      });
      final restored = await fetchById(user.id);
      if (restored == null) {
        throw const AppRepositoryException('Profil yeniden oluşturulamadı.');
      }
      return restored;
    }, 'Profil yeniden oluşturulamadı.');
  }

  Future<PlayerProfile?> fetchById(String userId) async {
    return guardRepositoryCall(() async {
      final row = await _client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
      if (row == null) return null;
      return PlayerProfile.fromJson(row);
    }, 'Profil yüklenemedi.');
  }

  Future<ListPage<PlayerProfile>> listPlayers({
    int offset = 0,
    String position = '',
    String location = '',
  }) async {
    return guardRepositoryCall(() async {
      final rows = await _client.rpc(
        'list_players',
        params: playerListParams(
          offset: offset,
          limit: ListPage.pageSize + 1,
          position: position,
          location: location,
        ),
      );
      return ListPage.fromFetched(mapRows(rows, PlayerProfile.fromJson));
    }, 'Oyuncular yüklenemedi.');
  }

  Future<List<PlayerProfile>> fetchMatchContacts(String matchId) async {
    return guardRepositoryCall(() async {
      final rows = await _client.rpc(
        'get_match_contacts',
        params: {'requested_match_id': matchId},
      );
      return (rows as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(PlayerProfile.fromJson)
          .toList();
    }, 'Maç katılımcıları yüklenemedi.');
  }

  Future<List<RateableMatch>> listRateableMatches(String playerId) async {
    return guardRepositoryCall(() async {
      final rows = await _client.rpc(
        'list_rateable_matches',
        params: {'requested_player_id': playerId},
      );
      return (rows as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(RateableMatch.fromJson)
          .toList();
    }, 'Puanlanabilir maçlar yüklenemedi.');
  }

  Future<void> submitPlayerRating({
    required String matchId,
    required String playerId,
    required int rating,
  }) async {
    if (rating < 1 || rating > 5) {
      throw const AppRepositoryException('Puan 1 ile 5 arasında olmalıdır.');
    }

    await guardRepositoryCall(() async {
      await _client.rpc(
        'submit_player_rating',
        params: {
          'requested_match_id': matchId,
          'requested_player_id': playerId,
          'requested_rating': rating,
        },
      );
    }, 'Oyuncu puanı kaydedilemedi.');
  }

  Future<void> updateCurrent({
    required String displayName,
    required String location,
    required String position,
    required String phoneNumber,
    String phoneVisibility = 'match',
  }) async {
    final userId = currentUserId;
    if (userId == null) {
      throw const AppRepositoryException('Oturum bulunamadı.');
    }

    final normalizedPhone = normalizePhoneNumber(phoneNumber);
    if (displayName.trim().length < 2) {
      throw const AppRepositoryException('Ad en az 2 karakter olmalı.');
    }
    if (!isPlayerPosition(position)) {
      throw const AppRepositoryException('Listeden bir mevki seçin.');
    }
    if (normalizedPhone == null) {
      throw const AppRepositoryException(
        'Geçerli bir telefon numarası girin. Örnek: 05123456789.',
      );
    }

    await guardRepositoryCall(() async {
      await _client
          .from('profiles')
          .update({
            'display_name': displayName.trim(),
            'location': location.trim().isEmpty ? null : location.trim(),
            'position': position,
          })
          .eq('id', userId);
      await _client.from('profile_contacts').upsert({
        'user_id': userId,
        'phone_number': normalizedPhone,
        'visibility': phoneVisibility,
      });
    }, 'Profil güncellenemedi.');
  }

  Future<void> setDiscoverable(bool value) async {
    final userId = currentUserId;
    if (userId == null) {
      throw const AppRepositoryException('Oturum bulunamadı.');
    }

    await guardRepositoryCall(() async {
      await _client
          .from('profiles')
          .update({'is_discoverable': value})
          .eq('id', userId);
    }, 'Arama görünürlüğü kaydedilemedi.');
  }
}

/// Boş süzgeçler sorguya hiç gitmez. Sayfa boyutu çağıranın verdiği sınırdır.
Map<String, dynamic> playerListParams({
  required int offset,
  required int limit,
  String position = '',
  String location = '',
}) {
  String? clean(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  return {
    'page_offset': offset < 0 ? 0 : offset,
    'page_limit': limit,
    'position_query': clean(position),
    'location_query': clean(location),
  };
}
