import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/chat_notification_repository.dart';
import '../models/chat_notification.dart';
import '../notifications/chat_presence.dart';
import '../notifications/chat_push.dart';
import '../notifications/local_chat_notifications.dart';
import '../widgets/motion_nav_bar.dart';
import '../widgets/goal_celebration.dart';
import '../widgets/motion_pages.dart';
import '../widgets/rise_in.dart';
import 'chat_notifications_screen.dart';
import 'create_match_screen.dart';
import 'dashboard_screen.dart';
import 'field_search_screen.dart';
import 'home_screen.dart';
import 'match_chat_screen.dart';
import 'player_explore_screen.dart';
import 'profile_screen.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  final _visited = <int>{0};
  var _refreshToken = 0;
  var _dashboardToken = 0;
  var _calendarToken = 0;
  final _alerts = ChatNotificationRepository();
  StreamSubscription<ChatNotification>? _alertSubscription;
  var _unread = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    LocalChatNotifications.instance.start();
    ChatPush.listen();
    _refreshUnread();
    _alertSubscription = _alerts.watchInserts().listen(_onAlert);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _alertSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshUnread();
  }

  Future<void> _refreshUnread() async {
    try {
      final count = await _alerts.unreadCount();
      if (mounted) setState(() => _unread = count);
    } catch (error, stackTrace) {
      logChatAlert(error, stackTrace);
    }
  }

  Future<void> _onAlert(ChatNotification notification) async {
    if (ChatPresence.matchId == notification.matchId) {
      try {
        await _alerts.markMatchRead(notification.matchId);
      } catch (error, stackTrace) {
        logChatAlert(error, stackTrace);
      }
      return;
    }
    if (mounted) setState(() => _unread += 1);
    final state = WidgetsBinding.instance.lifecycleState;
    final background =
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive;
    if (background) {
      // FCM etkinse sistem bildirimi zaten geliyor; ikinci kez gösterme.
      if (!ChatPush.isActive) {
        await LocalChatNotifications.instance.show(notification);
      }
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${notification.senderName}: ${notification.body}'),
        action: SnackBarAction(
          label: 'Aç',
          onPressed: () => _openChat(notification),
        ),
      ),
    );
  }

  Future<void> _openAlerts() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ChatNotificationsScreen()),
    );
    await _refreshUnread();
  }

  Future<void> _openChat(ChatNotification notification) async {
    try {
      await _alerts.markMatchRead(notification.matchId);
    } catch (error, stackTrace) {
      logChatAlert(error, stackTrace);
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MatchChatScreen(
          matchId: notification.matchId,
          matchTitle: notification.matchTitle,
        ),
      ),
    );
    await _refreshUnread();
  }

  static const homeLabel = 'Ana Sayfa';
  static const reservationsLabel = 'Rezervasyonlar';
  static const fieldsLabel = 'Sahalar';
  static const teamsLabel = 'Oyuncular';
  static const profileLabel = 'Profil';
  static const labels = [
    homeLabel,
    reservationsLabel,
    fieldsLabel,
    teamsLabel,
    profileLabel,
  ];

  void _openTab(int index, {bool calendar = false}) {
    setState(() {
      _currentIndex = index;
      _visited.add(index);
      if (calendar) _calendarToken++;
    });
  }

  Future<void> _createReservation() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CreateMatchScreen()),
    );
    if (created != true || !mounted) return;
    showGoalCelebration(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Rezervasyon kaydedildi.')),
    );
    setState(() {
      _refreshToken++;
      _dashboardToken++;
    });
  }

  void _refreshDashboard() {
    setState(() => _dashboardToken++);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(labels[_currentIndex]),
        actions: [
          IconButton(
            tooltip: 'Bildirimler',
            onPressed: _openAlerts,
            icon: Badge(
              isLabelVisible: _unread > 0,
              label: Text(_unread > 9 ? '9+' : '$_unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: MotionPages(
            index: _currentIndex,
            motions: const [
              MotionKind.rise,
              MotionKind.sweep,
              MotionKind.drift,
              MotionKind.pop,
              MotionKind.rise,
            ],
            children: [
              DashboardScreen(
                refreshToken: _dashboardToken,
                onCreate: _createReservation,
                onOpenReservations: () => _openTab(1),
                onOpenCalendar: () => _openTab(1, calendar: true),
                onOpenFields: () => _openTab(2),
                onOpenPlayers: () => _openTab(3),
              ),
              _visited.contains(1)
                  ? HomeScreen(
                      refreshToken: _refreshToken,
                      calendarToken: _calendarToken,
                      onChanged: _refreshDashboard,
                    )
                  : const SizedBox.shrink(),
              _visited.contains(2)
                  ? const FieldSearchScreen()
                  : const SizedBox.shrink(),
              _visited.contains(3)
                  ? const PlayerExploreScreen()
                  : const SizedBox.shrink(),
              _visited.contains(4)
                  ? const ProfileScreen()
                  : const SizedBox.shrink(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: MotionNavBar(
        index: _currentIndex,
        onTap: _openTab,
        items: const [
          MotionNavItem(icon: Icons.home_rounded, label: 'Ana Sayfa'),
          MotionNavItem(
            icon: Icons.calendar_month_rounded,
            label: 'Rezervasyon',
          ),
          MotionNavItem(icon: Icons.stadium_outlined, label: 'Sahalar'),
          MotionNavItem(icon: Icons.groups_rounded, label: 'Oyuncular'),
          MotionNavItem(icon: Icons.person_rounded, label: 'Profil'),
        ],
      ),
    );
  }
}
