import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('maç tarihi ve saati Türkçe açılır', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(
          builder: (context) {
            return TextButton(
              onPressed: () async {
                final date = await showDatePicker(
                  context: context,
                  locale: const Locale('tr', 'TR'),
                  helpText: 'Tarih seç',
                  cancelText: 'Vazgeç',
                  confirmText: 'Tamam',
                  initialDate: DateTime(2026, 10, 10),
                  firstDate: DateTime(2026, 10, 1),
                  lastDate: DateTime(2027, 10, 1),
                );
                if (date == null || !context.mounted) return;
                await showTimePicker(
                  context: context,
                  helpText: 'Saat seç',
                  cancelText: 'Vazgeç',
                  confirmText: 'Tamam',
                  hourLabelText: 'Saat',
                  minuteLabelText: 'Dakika',
                  initialTime: const TimeOfDay(hour: 20, minute: 30),
                  builder: (context, child) {
                    return MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        alwaysUse24HourFormat: true,
                      ),
                      child: child!,
                    );
                  },
                );
              },
              child: const Text('Saat seçici'),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Saat seçici'));
    await tester.pumpAndSettle();

    expect(find.text('Tarih seç'), findsOneWidget);
    expect(find.textContaining('Ekim'), findsWidgets);
    expect(find.text('Set time'), findsNothing);

    await tester.tap(find.text('Tamam'));
    await tester.pumpAndSettle();

    expect(find.text('Saat seç'), findsOneWidget);
    expect(find.text('Set time'), findsNothing);
    expect(find.text('AM'), findsNothing);
    expect(find.text('PM'), findsNothing);
  });
}
