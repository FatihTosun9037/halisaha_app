import 'package:flutter/widgets.dart';
import 'package:geocoding/geocoding.dart';
import 'package:latlong2/latlong.dart';

class LocationAddress {
  static final _geocoding = Geocoding(locale: const Locale('tr', 'TR'));

  static Future<String?> fromCoordinates(LatLng location) async {
    final placemarks = await _geocoding.placemarkFromCoordinates(
      location.latitude,
      location.longitude,
    );
    if (placemarks.isEmpty) return null;

    return formatPlacemark(placemarks.first);
  }

  static String? formatPlacemark(Placemark placemark) {
    final parts =
        <String?>[
              placemark.name,
              placemark.thoroughfare,
              placemark.subThoroughfare,
              placemark.subLocality,
              placemark.locality,
              placemark.subAdministrativeArea,
              placemark.administrativeArea,
            ]
            .whereType<String>()
            .map((part) => part.trim())
            .where((part) => part.isNotEmpty);

    final address = <String>[];
    for (final part in parts) {
      if (!address.any(
        (existing) => existing.toLowerCase() == part.toLowerCase(),
      )) {
        address.add(part);
      }
    }

    return address.isEmpty ? null : address.join(', ');
  }
}
