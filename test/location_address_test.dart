import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';
import 'package:halisaha_app/utils/location_address.dart';

void main() {
  test('adres parçalarını tekrar etmeden birleştirir', () {
    final address = LocationAddress.formatPlacemark(
      const Placemark(
        name: 'Kızılay',
        thoroughfare: 'Kızılay',
        subLocality: 'Çankaya',
        locality: 'Ankara',
      ),
    );

    expect(address, 'Kızılay, Çankaya, Ankara');
  });
}
