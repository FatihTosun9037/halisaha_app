import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/screens/splash_screen.dart';
import 'package:halisaha_app/theme/app_theme.dart';

void main() {
  testWidgets('açılış yazısı ilk karede görünür, sonra sönerek biter', (
    tester,
  ) async {
    var finished = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SplashScreen(onFinished: () => finished++),
      ),
    );

    expect(find.text(SplashScreen.title), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    final fade = tester.widget<Opacity>(
      find.byKey(const Key('splash-title-fade')),
    );
    expect(fade.opacity, 1);
    expect(finished, 0);

    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2000));

    final held = tester.widget<Opacity>(
      find.byKey(const Key('splash-title-fade')),
    );
    expect(held.opacity, 1);
    expect(finished, 0);

    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pump(const Duration(milliseconds: 50));
    expect(finished, 1);

    await tester.pumpWidget(const SizedBox());
  });
}
