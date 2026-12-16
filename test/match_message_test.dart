import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/data/list_page.dart';
import 'package:halisaha_app/data/match_message_repository.dart';
import 'package:halisaha_app/data/repository_exception.dart';
import 'package:halisaha_app/models/match_message.dart';
import 'package:halisaha_app/screens/match_chat_screen.dart';

void main() {
  test('gönderen adını profilden okur', () {
    final message = MatchMessage.fromJson({
      'id': 'm1',
      'match_id': 'match',
      'sender_id': 'u1',
      'body': 'Saat kaçta?',
      'created_at': '2026-10-06T18:00:00Z',
      'profiles': {'display_name': 'Fatih'},
    });

    expect(message.displayName, 'Fatih');
    expect(message.body, 'Saat kaçta?');
  });

  test('adı gelmeyen mesaj Oyuncu olur', () {
    final message = MatchMessage.fromJson({
      'id': 'm1',
      'match_id': 'match',
      'sender_id': 'u1',
      'body': 'Geliyorum',
      'created_at': '2026-10-06T18:00:00Z',
    });

    expect(message.displayName, 'Oyuncu');
    expect(message.hasResolvedName, isFalse);
  });

  test('boş ve uzun mesaj reddedilir', () {
    expect(
      () => requireMessageBody('   '),
      throwsA(
        isA<AppRepositoryException>().having(
          (error) => error.message,
          'message',
          'Mesaj boş olamaz.',
        ),
      ),
    );
    expect(
      () => requireMessageBody('a' * 1001),
      throwsA(isA<AppRepositoryException>()),
    );
    expect(requireMessageBody('  tamam  '), 'tamam');
  });

  testWidgets('sohbet mesajı gösterir ve gönderir', (tester) async {
    final repository = _FakeMatchMessageRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: MatchChatScreen(
          matchId: 'match',
          matchTitle: 'Akşam maçı',
          repository: repository,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Saat kaçta?'), findsOneWidget);
    expect(find.text('Fatih'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Geliyorum');
    await tester.tap(find.byTooltip('Gönder'));
    await tester.pump();

    expect(repository.sent, 'Geliyorum');
    expect(find.text('Geliyorum'), findsOneWidget);
  });
}

class _FakeMatchMessageRepository extends MatchMessageRepository {
  String? sent;

  @override
  String? get currentUserId => 'me';

  @override
  Future<ListPage<MatchMessage>> listMessages({
    required String matchId,
    int offset = 0,
  }) async {
    return ListPage(
      items: [
        MatchMessage(
          id: 'm1',
          matchId: matchId,
          senderId: 'other',
          body: 'Saat kaçta?',
          createdAt: DateTime(2026, 10, 6, 21),
          displayName: 'Fatih',
        ),
      ],
      hasMore: false,
    );
  }

  @override
  Stream<MatchMessage> watchInserts(String matchId) => const Stream.empty();

  @override
  Future<MatchMessage> sendMessage({
    required String matchId,
    required String body,
  }) async {
    sent = requireMessageBody(body);
    return MatchMessage(
      id: 'm2',
      matchId: matchId,
      senderId: 'me',
      body: sent!,
      createdAt: DateTime(2026, 10, 6, 21, 5),
      displayName: 'Ben',
    );
  }
}
