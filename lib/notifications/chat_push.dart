import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../navigation/app_navigator.dart';
import '../screens/match_chat_screen.dart';

@pragma('vm:entry-point')
Future<void> chatPushBackground(RemoteMessage message) async {}

class ChatPush {
  static var _prepared = false;

  static Future<void> prepare() async {
    if (_prepared || kIsWeb) return;
    final mobile =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (!mobile) return;
    try {
      await Firebase.initializeApp().timeout(const Duration(seconds: 3));
      FirebaseMessaging.onBackgroundMessage(chatPushBackground);
      _prepared = true;
    } catch (error, stackTrace) {
      debugPrint('halisaha.repository: $error');
      debugPrint('$stackTrace');
    }
  }

  static Future<void> listen() async {
    if (!_prepared) return;
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission();
    await _saveToken(await messaging.getToken());
    messaging.onTokenRefresh.listen(_saveToken);
    FirebaseMessaging.onMessageOpenedApp.listen(_open);
    final initial = await messaging.getInitialMessage();
    if (initial != null) _open(initial);
  }

  static Future<void> _saveToken(String? token) async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (token == null || userId == null) return;
    try {
      await Supabase.instance.client.from('device_tokens').upsert({
        'token': token,
        'user_id': userId,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (error, stackTrace) {
      debugPrint('halisaha.repository: $error');
      debugPrint('$stackTrace');
    }
  }

  static void _open(RemoteMessage message) {
    final matchId = message.data['match_id'];
    if (matchId is! String || matchId.isEmpty) return;
    final title = message.data['match_title']?.toString();
    appNavigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => MatchChatScreen(
          matchId: matchId,
          matchTitle: title == null || title.isEmpty ? 'Sohbet' : title,
        ),
      ),
    );
  }
}
