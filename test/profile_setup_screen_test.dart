import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/models/player_profile.dart';
import 'package:halisaha_app/screens/profile_setup_screen.dart';
import 'package:halisaha_app/theme/app_theme.dart';

void main() {
  testWidgets('seçilen mevki kayda gider', (tester) async {
    String? savedPosition;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ProfileSetupScreen(
          profile: const PlayerProfile(id: '1', displayName: 'Fatih Tosun'),
          onSave:
              ({
                required String displayName,
                required String location,
                required String position,
                required String phoneNumber,
              }) async {
                savedPosition = position;
              },
        ),
      ),
    );

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Fatih Tosun');
    await tester.enterText(fields.at(1), 'Kampüs');
    await tester.enterText(fields.at(2), '05321112233');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forvet').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Devam et'));
    await tester.pumpAndSettle();

    expect(savedPosition, 'Forvet');
  });
}