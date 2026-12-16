import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class DeviceLocation {
  static Future<LatLng> getCurrentLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const DeviceLocationException('Cihazın konum servisi kapalı.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const DeviceLocationException('Konum izni verilmedi.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw const DeviceLocationException(
        'Konum izni ayarlardan etkinleştirilmeli.',
      );
    }

    // Birkaç dakikalık son konum yeterince iyi: GPS'i hiç beklemeden döner.
    // (Web'de son konum yoktur.)
    final recent = await _lastKnown();
    if (recent != null &&
        DateTime.now().difference(recent.timestamp) <
            const Duration(minutes: 3)) {
      return LatLng(recent.latitude, recent.longitude);
    }

    try {
      // Saha aramak için birkaç yüz metre yeter; yüksek hassasiyet kapalı
      // alanda GPS'i uzun süre bekletir.
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      return LatLng(position.latitude, position.longitude);
    } catch (_) {
      if (recent != null) return LatLng(recent.latitude, recent.longitude);
      throw const DeviceLocationException(
        'Konum zamanında alınamadı. Açık alanda ya da konum servisi '
        'açıkken tekrar dene.',
      );
    }
  }

  static Future<Position?> _lastKnown() async {
    if (kIsWeb) return null;
    try {
      return await Geolocator.getLastKnownPosition();
    } catch (_) {
      return null;
    }
  }
}

class DeviceLocationException implements Exception {
  const DeviceLocationException(this.message);

  final String message;

  @override
  String toString() => message;
}
