import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/chat_notification_repository.dart';
import '../data/match_message_repository.dart';
import '../notifications/chat_presence.dart';
import '../data/repository_exception.dart';
import '../models/match_message.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';
import '../widgets/async_body.dart';

class MatchChatScreen extends StatefulWidget {
  const MatchChatScreen({
    super.key,
    required this.matchId,
    required this.matchTitle,
    this.repository,
  });

  final String matchId;
  final String matchTitle;
  final MatchMessageRepository? repository;

  @override
  State<MatchChatScreen> createState() => _MatchChatScreenState();
}

class _MatchChatScreenState extends State<MatchChatScreen> {
  late final MatchMessageRepository _repository;
  final _textController = TextEditingController();
  final _messages = <MatchMessage>[];
  StreamSubscription<MatchMessage>? _inserts;
  var _loading = true;
  var _loadingOlder = false;
  var _sending = false;
  var _hasMore = false;
  var _serverCount = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? MatchMessageRepository();
    ChatPresence.matchId = widget.matchId;
    _inserts = _repository.watchInserts(widget.matchId).listen(_merge);
    _load();
    ChatNotificationRepository().markMatchRead(widget.matchId).catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      logChatAlert(error, stackTrace);
    });
  }

  @override
  void dispose() {
    if (ChatPresence.matchId == widget.matchId) ChatPresence.matchId = null;
    _inserts?.cancel();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _load({bool older = false}) async {
    if (older && (_loadingOlder || !_hasMore)) return;
    setState(() {
      if (older) {
        _loadingOlder = true;
      } else if (_messages.isEmpty) {
        _loading = true;
        _error = null;
      }
    });
    try {
      final page = await _repository.listMessages(
        matchId: widget.matchId,
        offset: older ? _serverCount : 0,
      );
      if (!mounted) return;
      setState(() {
        _mergeAll(page.items);
        _hasMore = page.hasMore;
        _serverCount += page.items.length;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      final message = userVisibleError(error);
      if (older || _messages.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      } else {
        setState(() => _error = message);
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingOlder = false;
        });
      }
    }
  }

  void _merge(MatchMessage message) {
    if (!mounted) return;
    setState(() => _mergeAll([message]));
  }

  void _mergeAll(List<MatchMessage> incoming) {
    final byId = {for (final message in _messages) message.id: message};
    for (final message in incoming) {
      final previous = byId[message.id];
      byId[message.id] = previous == null
          ? message
          : message.hasResolvedName
          ? message
          : previous;
    }
    _messages
      ..clear()
      ..addAll(byId.values)
      ..sort((a, b) {
        final byTime = a.createdAt.compareTo(b.createdAt);
        if (byTime != 0) return byTime;
        return a.id.compareTo(b.id);
      });
  }

  Future<void> _send() async {
    final raw = _textController.text;
    if (raw.trim().isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final message = await _repository.sendMessage(
        matchId: widget.matchId,
        body: raw,
      );
      if (!mounted) return;
      _textController.clear();
      setState(() => _mergeAll([message]));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = _repository.currentUserId;
    return Scaffold(
      appBar: AppBar(title: Text(widget.matchTitle)),
      body: Column(
        children: [
          Expanded(
            child: AsyncBody(
              isLoading: _loading && _messages.isEmpty,
              errorMessage: _messages.isEmpty ? _error : null,
              isEmpty: _messages.isEmpty,
              emptyMessage: 'Henüz mesaj yok. İlk mesajı sen yaz.',
              emptyIcon: Icons.chat_bubble_outline,
              onRetry: _error == null ? null : () => _load(),
              child: ListView.builder(
                reverse: true,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                itemCount: _messages.length + (_hasMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (_hasMore && index == _messages.length) {
                    return TextButton(
                      onPressed: _loadingOlder
                          ? null
                          : () => _load(older: true),
                      child: Text(
                        _loadingOlder ? 'Yükleniyor...' : 'Daha eski mesajlar',
                      ),
                    );
                  }
                  final message = _messages[_messages.length - 1 - index];
                  return _MessageBubble(
                    message: message,
                    mine: message.senderId == userId,
                  );
                },
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(hintText: 'Mesaj yaz'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Gönder',
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.mine});

  final MatchMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Card(
          color: mine ? context.palette.mintDeep : context.palette.surface,
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!mine)
                  Text(
                    message.displayName,
                    style: text.labelLarge?.copyWith(
                      color: context.palette.clay,
                    ),
                  ),
                Text(
                  message.body,
                  style: text.bodyLarge?.copyWith(
                    color: mine ? context.palette.onDeep : context.palette.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatMessageClock(message.createdAt),
                  style: text.bodyMedium?.copyWith(
                    fontSize: 12,
                    color: mine
                        ? context.palette.onDeep.withValues(alpha: 0.72)
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
