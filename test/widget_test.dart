// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:halisaha_app/auth/google_sign_in_screen.dart';
import 'package:halisaha_app/models/match_listing.dart';
import 'package:halisaha_app/theme/app_theme.dart';
import 'package:halisaha_app/widgets/match_card.dart';

void main() {
  testWidgets('Google ile giriş butonu OAuth servisini çağırır', (
    tester,
  ) async {
    var didCallSignIn = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: GoogleSignInScreen(
          onGoogleSignIn: () async => didCallSignIn = true,
        ),
      ),
    );

    await tester.ensureVisible(find.text('Google ile devam et'));
    await tester.tap(find.text('Google ile devam et'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(didCallSignIn, isTrue);
  });

  testWidgets('İlan sahibi ise sil butonu görünür', (tester) async {
    final match = MatchListing(
      id: 'm1',
      organizerId: 'u1',
      title: 'Akşam maçı',
      startsAt: DateTime(2026, 10, 1, 20, 0),
      location: 'Merkez Kampüs',
      maxPlayers: 10,
      status: 'open',
      participantIds: const ['u2'],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MatchCard(match: match, currentUserId: 'u1', onDelete: () {}),
      ),
    );

    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
  });
}
