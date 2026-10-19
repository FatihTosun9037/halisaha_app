import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chat_notification.dart';
import 'repository_exception.dart';

class ChatNotificationRepository {
  ChatNotificationRepository({this._client});

  final SupabaseClient? _client;

  SupabaseClient get client => _client ?? Supabase.instance.client;

  String? get currentUserId => client.auth.currentUser?.id;

  Future<List<ChatNotification>> listRecent() {
    return guardRepositoryCall(() async {
      final userId = currentUserId;
      if (userId == null) return const <ChatNotification>[];
      final rows = await client
          .from('chat_notifications')
          .select(
            'id, match_id, sender_name, match_title, body, created_at, read_at',
          )
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(40);
      return (rows as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(ChatNotification.fromJson)
          .toList();
    }, 'Bildirimler yüklenemedi.');
  }

  Future<int> unreadCount() {
    return guardRepositoryCall(() async {
      final userId = currentUserId;
      if (userId == null) return 0;
      return client
          .from('chat_notifications')
          .count()
          .eq('user_id', userId)
          .isFilter('read_at', null);
    }, 'Bildirimler yüklenemedi.');
  }

  Future<void> markMatchRead(String matchId) {
    return guardRepositoryCall(() async {
      final userId = currentUserId;
      if (userId == null) return;
      await client
          .from('chat_notifications')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('user_id', userId)
          .eq('match_id', matchId)
          .isFilter('read_at', null);
    }, 'Bildirim güncellenemedi.');
  }

  Future<void> markAllRead() {
    return guardRepositoryCall(() async {
      final userId = currentUserId;
      if (userId == null) return;
      await client
          .from('chat_notifications')
          .update({'read_at': DateTime.now().toUtc().toIso8601String()})
          .eq('user_id', userId)
          .isFilter('read_at', null);
    }, 'Bildirim güncellenemedi.');
  }

  Stream<ChatNotification> watchInserts() {
    final userId = currentUserId;
    if (userId == null) return const Stream.empty();
    final controller = StreamController<ChatNotification>();
    final channel = client.channel('chat-notifications:$userId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'chat_notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            final record = payload.newRecord;
            if (record.isEmpty || controller.isClosed) return;
            controller.add(ChatNotification.fromJson(record));
          },
        )
        .subscribe();
    controller.onCancel = () {
      client.removeChannel(channel);
    };
    return controller.stream;
  }
}

void logChatAlert(Object error, StackTrace stackTrace) {
  debugPrint('halisaha.repository: $error');
  debugPrint('$stackTrace');
}
