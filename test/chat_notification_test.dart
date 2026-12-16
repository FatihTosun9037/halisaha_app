import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/data/chat_notification_repository.dart';
import 'package:halisaha_app/models/chat_notification.dart';
import 'package:halisaha_app/screens/chat_notifications_screen.dart';

void main() {
  test('okunmamış bildirimi ayırır', () {
    final unread = ChatNotification.fromJson({
      'id': 'n1',
      'match_id': 'm1',
      'sender_name': 'Ayşe',
      'match_title': 'Akşam maçı',
      'body': 'Geliyorum',
      'created_at': '2026-10-06T18:00:00Z',
      'read_at': null,
    });
    expect(unread.isRead, isFalse);
    expect(unread.senderName, 'Ayşe');
  });

  testWidgets('bildirim paneli mesajı gösterir', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChatNotificationsScreen(repository: _FakeAlerts()),
      ),
    );
    await tester.pump();

    expect(find.text('Akşam maçı'), findsOneWidget);
    expect(find.text('Ayşe: Geliyorum'), findsOneWidget);
  });
}

class _FakeAlerts extends ChatNotificationRepository {
  @override
  Future<List<ChatNotification>> listRecent() async {
    return [
      ChatNotification(
        id: 'n1',
        matchId: 'm1',
        senderName: 'Ayşe',
        matchTitle: 'Akşam maçı',
        body: 'Geliyorum',
        createdAt: DateTime(2026, 10, 6, 21),
        isRead: false,
      ),
    ];
  }
}
