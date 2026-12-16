import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/data/nearby_pitch_search.dart';
import 'package:halisaha_app/theme/app_theme.dart';
import 'package:halisaha_app/widgets/nearby_pitch_rail.dart';
import 'package:latlong2/latlong.dart';

void main() {
  testWidgets('yakın sahalar küçük kartlarda ad ve mesafe gösterir', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: NearbyPitchRail(
            locate: () async => const LatLng(41.008, 28.998),
            loadPitches: (_) async => const [
              NearbyPitch(
                name: 'Moda Halı Saha',
                area: 'Moda, İstanbul',
                latitude: 41.01,
                longitude: 29.0,
                distanceMeters: 420,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Yakınındaki sahalar'), findsOneWidget);
    expect(find.text('Moda Halı Saha'), findsOneWidget);
    expect(find.text('420 m'), findsOneWidget);
    expect(find.text('Moda, İstanbul'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
