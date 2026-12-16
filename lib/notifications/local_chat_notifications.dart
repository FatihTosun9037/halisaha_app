import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/chat_notification.dart';
import '../navigation/app_navigator.dart';
import '../screens/match_chat_screen.dart';
import 'package:material_ui/material_ui.dart';

class LocalChatNotifications {
  LocalChatNotifications._();

  static final instance = LocalChatNotifications._();
  final _plugin = FlutterLocalNotificationsPlugin();
  var _ready = false;

  static const _channel = AndroidNotificationDetails(
    'match_chat',
    'Maç sohbeti',
    channelDescription: 'Yeni maç mesajları',
    importance: Importance.high,
    priority: Priority.high,
  );

  Future<void> start() async {
    if (_ready || kIsWeb) return;
    final mobile =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (!mobile) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
        onDidReceiveNotificationResponse: _open,
      );
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      _ready = true;
    } catch (error, stackTrace) {
      debugPrint('halisaha.repository: $error');
      debugPrint('$stackTrace');
    }
  }

  Future<void> show(ChatNotification notification) async {
    if (!_ready) return;
    final preview = notification.body.length > 120
        ? '${notification.body.substring(0, 117)}...'
        : notification.body;
    await _plugin.show(
      id: notification.id.hashCode & 0x7fffffff,
      title: notification.matchTitle,
      body: '${notification.senderName}: $preview',
      notificationDetails: const NotificationDetails(
        android: _channel,
        iOS: DarwinNotificationDetails(),
      ),
      payload: '${notification.matchId}\n${notification.matchTitle}',
    );
  }

  static void _open(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    final split = payload.split('\n');
    final matchId = split.first;
    final title = split.length > 1 ? split.sublist(1).join('\n') : 'Sohbet';
    appNavigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => MatchChatScreen(matchId: matchId, matchTitle: title),
      ),
    );
  }
}
