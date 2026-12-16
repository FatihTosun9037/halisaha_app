import 'package:material_ui/material_ui.dart';

import '../data/chat_notification_repository.dart';
import '../data/repository_exception.dart';
import '../models/chat_notification.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';
import '../widgets/async_body.dart';
import '../widgets/list_group.dart';
import 'match_chat_screen.dart';

class ChatNotificationsScreen extends StatefulWidget {
  const ChatNotificationsScreen({super.key, this.repository});

  final ChatNotificationRepository? repository;

  @override
  State<ChatNotificationsScreen> createState() =>
      _ChatNotificationsScreenState();
}

class _ChatNotificationsScreenState extends State<ChatNotificationsScreen> {
  late final ChatNotificationRepository _repository;
  List<ChatNotification> _items = const [];
  var _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ChatNotificationRepository();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final items = await _repository.listRecent();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = userVisibleError(error);
        _loading = false;
      });
    }
  }

  Future<void> _open(ChatNotification notification) async {
    try {
      await _repository.markMatchRead(notification.matchId);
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
    if (mounted) await _load();
  }

  Future<void> _markAll() async {
    try {
      await _repository.markAllRead();
      if (mounted) await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final unread = _items.where((item) => !item.isRead).length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bildirimler'),
        actions: [
          if (unread > 0)
            TextButton(onPressed: _markAll, child: const Text('Okundu')),
        ],
      ),
      body: AsyncBody(
        isLoading: _loading,
        errorMessage: _error,
        isEmpty: _items.isEmpty,
        emptyIcon: Icons.notifications_none,
        emptyMessage: 'Yeni sohbet bildirimi yok.',
        onRetry: _error == null ? null : _load,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _items.length,
          itemBuilder: (context, index) {
            final item = _items[index];
            final palette = context.palette;
            return GroupedRow(
              index: index,
              count: _items.length,
              onTap: () => _open(item),
              child: ListRow(
                leading: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    PersonAvatar(name: item.senderName),
                    if (!item.isRead)
                      Positioned(
                        right: -1,
                        top: -1,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: palette.gold,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: palette.surface,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                title: item.matchTitle,
                subtitle: '${item.senderName}: ${item.body}',
                trailing: Text(
                  formatMessageStamp(item.createdAt),
                  style: TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: item.isRead ? palette.muted : palette.mint,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
