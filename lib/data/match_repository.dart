import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/lineup_slot.dart';
import '../models/match_invite.dart';
import '../models/match_listing.dart';
import 'list_page.dart';
import 'repository_exception.dart';

class MatchRepository {
  MatchRepository({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static const _select =
      'id, organizer_id, title, starts_at, location, max_players, '
      'needed_position, fee_per_person, latitude, longitude, status, '
      'format, audience, '
      'match_participants(user_id)';

  String? get currentUserId => _client.auth.currentUser?.id;

  Future<ListPage<MatchListing>> listOpenMatches({int offset = 0}) async {
    return guardRepositoryCall(() async {
      final rows = await _client
          .from('matches')
          .select(_select)
          .eq('status', 'open')
          .gt('starts_at', DateTime.now().toUtc().toIso8601String())
          .order('starts_at')
          .order('id')
          .range(offset, inclusiveRangeEnd(offset));
      return ListPage.fromFetched(mapRows(rows, MatchListing.fromJson));
    }, 'Maçlar yüklenemedi.');
  }

  Future<void> createMatch(CreateMatchInput input) async {
    final userId = currentUserId;
    if (userId == null) {
      throw const AppRepositoryException('Oturum bulunamadı.');
    }

    await guardRepositoryCall(() async {
      input.validate();
      await _ensurePhoneExists(userId);
      await _client.rpc(
        'create_match',
        params: {
          'p_title': input.title.trim(),
          'p_starts_at': input.startsAt.toUtc().toIso8601String(),
          'p_location': input.location.trim(),
          'p_max_players': input.maxPlayers,
          'p_needed_position': input.neededPosition?.trim().isEmpty == true
              ? null
              : input.neededPosition?.trim(),
          'p_fee_per_person': input.feePerPerson?.trim().isEmpty == true
              ? null
              : input.feePerPerson?.trim(),
          'p_latitude': input.latitude,
          'p_longitude': input.longitude,
          'p_format': input.format,
          'p_audience': input.audience,
        },
      );
    }, 'Maç oluşturulamadı.');
  }

  Future<void> _ensurePhoneExists(String userId) async {
    final contact = await _client
        .from('profile_contacts')
        .select('user_id')
        .eq('user_id', userId)
        .maybeSingle();
    if (contact == null) {
      throw const AppRepositoryException(
        'Maça katılmak veya maç oluşturmak için profilinize telefon numarası ekleyin.',
      );
    }
  }

  Future<void> joinMatch(String matchId) async {
    final userId = currentUserId;
    if (userId == null) {
      throw const AppRepositoryException('Oturum bulunamadı.');
    }

    await guardRepositoryCall(() async {
      await _ensurePhoneExists(userId);
      await _client.from('match_participants').insert({
        'match_id': matchId,
        'user_id': userId,
      });
    }, 'Maça katılınamadı.');
  }

  Future<void> leaveMatch(String matchId) async {
    final userId = currentUserId;
    if (userId == null) {
      throw const AppRepositoryException('Oturum bulunamadı.');
    }

    await guardRepositoryCall(() async {
      await _client
          .from('match_participants')
          .delete()
          .eq('match_id', matchId)
          .eq('user_id', userId);
    }, 'Katılım iptal edilemedi.');
  }

  Future<void> deleteMatch(String matchId) async {
    final userId = currentUserId;
    if (userId == null) {
      throw const AppRepositoryException('Oturum bulunamadı.');
    }

    await guardRepositoryCall(() async {
      await _client
          .from('matches')
          .delete()
          .eq('id', matchId)
          .eq('organizer_id', userId);
    }, 'Rezervasyon silinemedi.');
  }

  /// Oyuncu doğrudan kadroya girmez; daveti kabul edince katılımcı olur.
  Future<void> invitePlayer(String matchId, String playerId) async {
    await guardRepositoryCall(() async {
      await _client.rpc(
        'invite_match_player',
        params: {'p_match_id': matchId, 'p_player_id': playerId},
      );
    }, 'Oyuncu davet edilemedi.');
  }

  Future<List<MatchInvite>> listMyInvites() async {
    return guardRepositoryCall(() async {
      final rows = await _client.rpc('list_my_match_invites');
      return mapRows(rows, MatchInvite.fromJson);
    }, 'Davetler yüklenemedi.');
  }

  Future<void> acceptInvite(String matchId) async {
    await guardRepositoryCall(() async {
      await _client.rpc(
        'accept_match_invite',
        params: {'p_match_id': matchId},
      );
    }, 'Davet kabul edilemedi.');
  }

  Future<void> declineInvite(String matchId) async {
    await guardRepositoryCall(() async {
      await _client.rpc(
        'decline_match_invite',
        params: {'p_match_id': matchId},
      );
    }, 'Davet reddedilemedi.');
  }

  Future<void> removePlayer(String matchId, String playerId) async {
    await guardRepositoryCall(() async {
      await _client.rpc(
        'remove_match_player',
        params: {'p_match_id': matchId, 'p_player_id': playerId},
      );
    }, 'Oyuncu kadrodan çıkarılamadı.');
  }

  Future<void> inviteByPhone(String matchId, String phoneNumber) async {
    await guardRepositoryCall(() async {
      await _client.rpc(
        'invite_player_by_phone',
        params: {'p_match_id': matchId, 'p_phone_number': phoneNumber},
      );
    }, 'Davet kaydedilemedi.');
  }

  Future<List<({String id, String label})>> listRoster(String matchId) async {
    return guardRepositoryCall(() async {
      final memberRows = await _client
          .from('match_participants')
          .select('user_id')
          .eq('match_id', matchId);
      final ids = <String>[
        for (final row in memberRows as List<dynamic>)
          if (row is Map && row['user_id'] is String) row['user_id'] as String,
      ];
      if (ids.isEmpty) return const <({String id, String label})>[];

      final profileRows = await _client
          .from('profiles')
          .select('id, display_name')
          .inFilter('id', ids);
      final names = <String, String>{
        for (final row in profileRows as List<dynamic>)
          if (row is Map && row['id'] is String)
            row['id'] as String: (row['display_name'] as String?)?.trim() ?? '',
      };
      return [
        for (final id in ids)
          (
            id: id,
            label: (names[id] == null || names[id]!.isEmpty)
                ? 'Oyuncu'
                : names[id]!,
          ),
      ];
    }, 'Kadro yüklenemedi.');
  }

  Future<List<LineupSlot>> listLineup(String matchId) async {
    return guardRepositoryCall(() async {
      final rows = await _client
          .from('match_lineup')
          .select('user_id, side, x, y')
          .eq('match_id', matchId);
      return mapRows(rows, LineupSlot.fromJson);
    }, 'Diziliş yüklenemedi.');
  }

  Future<void> clearLineupSlot({
    required String matchId,
    required String userId,
  }) async {
    await guardRepositoryCall(() async {
      await _client
          .from('match_lineup')
          .delete()
          .eq('match_id', matchId)
          .eq('user_id', userId);
    }, 'Diziliş silinemedi.');
  }

  Future<void> saveLineupSlot({
    required String matchId,
    required LineupSlot slot,
  }) async {
    await guardRepositoryCall(() async {
      await _client.from('match_lineup').upsert({
        'match_id': matchId,
        'user_id': slot.userId,
        'side': slot.side,
        'x': slot.x,
        'y': slot.y,
      });
    }, 'Diziliş kaydedilemedi.');
  }
}
