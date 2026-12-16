import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../navigation/app_navigator.dart';
import '../screens/match_chat_screen.dart';

@pragma('vm:entry-point')
Future<void> chatPushBackground(RemoteMessage message) async {}

class ChatPush {
  static var _prepared = false;
  static String? _token;
  static StreamSubscription<String>? _tokenRefresh;
  static StreamSubscription<RemoteMessage>? _openedApp;
  static var _initialHandled = false;

  /// Jeton sunucuya yazıldıysa kapalı uygulamaya FCM ulaşır. Bu durumda
  /// arka planda ayrıca yerel bildirim gösterilmez; yoksa aynı mesaj iki kez çalar.
  static bool get isActive => _prepared && _token != null;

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
      debugPrint('halisaha.push: $error');
      debugPrint('$stackTrace');
    }
  }

  /// Her oturum açılışında çağrılabilir. Dinleyiciler yalnızca bir kez kurulur;
  /// tekrar çağrı sadece jetonu yeni kullanıcıya bağlar.
  static Future<void> listen() async {
    if (!_prepared) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      await _saveToken(await messaging.getToken());
      _tokenRefresh ??= messaging.onTokenRefresh.listen(_saveToken);
      _openedApp ??= FirebaseMessaging.onMessageOpenedApp.listen(_open);
      if (!_initialHandled) {
        _initialHandled = true;
        final initial = await messaging.getInitialMessage();
        if (initial != null) _open(initial);
      }
    } catch (error, stackTrace) {
      debugPrint('halisaha.push: $error');
      debugPrint('$stackTrace');
    }
  }

  /// Çıkıştan ÖNCE çağrılmalı: satır silme isteği hâlâ oturumla yapılır.
  /// Aksi halde bu cihaz bir sonraki kullanıcıya rağmen eski hesabın
  /// mesajlarını almaya devam eder.
  static Future<void> forgetDevice() async {
    final token = _token;
    _token = null;
    if (!_prepared || token == null) return;
    try {
      await Supabase.instance.client
          .from('device_tokens')
          .delete()
          .eq('token', token);
    } catch (error, stackTrace) {
      debugPrint('halisaha.push: $error');
      debugPrint('$stackTrace');
    }
    try {
      // Jetonu FCM tarafında da düşür; sonraki girişte yenisi üretilir.
      await FirebaseMessaging.instance.deleteToken();
    } catch (error, stackTrace) {
      debugPrint('halisaha.push: $error');
      debugPrint('$stackTrace');
    }
  }

  static Future<void> _saveToken(String? token) async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (token == null || userId == null) return;
    try {
      // Jeton başka bir hesaba kayıtlıysa düz upsert RLS'e takılır.
      // RPC jetonu oturumdaki kullanıcıya taşır.
      await Supabase.instance.client.rpc(
        'register_device_token',
        params: {'p_token': token},
      );
      _token = token;
    } catch (error, stackTrace) {
      debugPrint('halisaha.push: $error');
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
