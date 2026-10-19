import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/match_message.dart';
import 'list_page.dart';
import 'repository_exception.dart';

class MatchMessageRepository {
  MatchMessageRepository({this._client});

  final SupabaseClient? _client;

  SupabaseClient get client => _client ?? Supabase.instance.client;

  String? get currentUserId => client.auth.currentUser?.id;

  static const _select =
      'id, match_id, sender_id, body, created_at, profiles(display_name)';

  Future<ListPage<MatchMessage>> listMessages({
    required String matchId,
    int offset = 0,
  }) {
    return guardRepositoryCall(() async {
      final rows = await client
          .from('match_messages')
          .select(_select)
          .eq('match_id', matchId)
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .range(offset, inclusiveRangeEnd(offset));
      final page = ListPage.fromFetched(mapRows(rows, MatchMessage.fromJson));
      return ListPage(
        items: page.items.reversed.toList(),
        hasMore: page.hasMore,
      );
    }, 'Mesajlar yüklenemedi.');
  }

  Future<MatchMessage> sendMessage({
    required String matchId,
    required String body,
  }) {
    return guardRepositoryCall(() async {
      final userId = currentUserId;
      if (userId == null) {
        throw const AppRepositoryException('Oturum bulunamadı.');
      }
      final normalized = requireMessageBody(body);
      final row = await client
          .from('match_messages')
          .insert({
            'match_id': matchId,
            'sender_id': userId,
            'body': normalized,
          })
          .select(_select)
          .single();
      return MatchMessage.fromJson(row);
    }, 'Mesaj gönderilemedi.');
  }

  Stream<MatchMessage> watchInserts(String matchId) {
    final controller = StreamController<MatchMessage>();
    final channel = client.channel('match-messages:$matchId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'match_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'match_id',
            value: matchId,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            if (record.isEmpty) return;
            unawaited(_emitInserted(controller, record));
          },
        )
        .subscribe();
    controller.onCancel = () {
      client.removeChannel(channel);
    };
    return controller.stream;
  }

  Future<void> _emitInserted(
    StreamController<MatchMessage> controller,
    Map<String, dynamic> record,
  ) async {
    if (controller.isClosed) return;
    try {
      var message = MatchMessage.fromJson(record);
      if (!message.hasResolvedName) {
        final profile = await client
            .from('profiles')
            .select('display_name')
            .eq('id', message.senderId)
            .maybeSingle();
        final name = profile?['display_name']?.toString().trim();
        if (name != null && name.isNotEmpty) {
          message = message.copyWith(displayName: name);
        }
      }
      if (!controller.isClosed) controller.add(message);
    } catch (error, stackTrace) {
      debugPrint('halisaha.repository: $error');
      debugPrint('$stackTrace');
    }
  }
}
