import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/repository_exception.dart';
import '../utils/device_location.dart';

class SelectMatchLocationScreen extends StatefulWidget {
  const SelectMatchLocationScreen({super.key, this.initialLocation});

  final LatLng? initialLocation;

  @override
  State<SelectMatchLocationScreen> createState() =>
      _SelectMatchLocationScreenState();
}

class _SelectMatchLocationScreenState extends State<SelectMatchLocationScreen> {
  late LatLng _selected;
  LatLng? _deviceLocation;
  String? _locationError;
  bool _isLocating = true;
  bool _mapReady = false;
  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    _selected = widget.initialLocation ?? const LatLng(41.0082, 28.9784);
    _loadCurrentLocation();
  }

  Future<void> _loadCurrentLocation() async {
    try {
      final location = await DeviceLocation.getCurrentLocation();
      if (!mounted) return;
      setState(() {
        _deviceLocation = location;
        if (widget.initialLocation == null) _selected = location;
        _isLocating = false;
      });
      if (_mapReady) _mapController.move(location, 14);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locationError = userVisibleError(error);
        _isLocating = false;
      });
    }
  }

  Future<void> _useCurrentLocation() async {
    try {
      final location = await DeviceLocation.getCurrentLocation();
      if (!mounted) return;
      setState(() {
        _deviceLocation = location;
        _selected = location;
        _locationError = null;
      });
      _mapController.move(location, 14);
    } catch (error) {
      if (!mounted) return;
      setState(() => _locationError = userVisibleError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Haritadan konum seç'),
        actions: [
          IconButton(
            tooltip: 'Mevcut konumuma git',
            onPressed: _useCurrentLocation,
            icon: const Icon(Icons.my_location),
          ),
          TextButton.icon(
            onPressed: () => Navigator.of(context).pop(_selected),
            icon: const Icon(Icons.check),
            label: const Text('Seç'),
          ),
        ],
      ),
      body: _isLocating
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _deviceLocation ?? _selected,
                    initialZoom: 14,
                    onMapReady: () {
                      _mapReady = true;
                      if (_deviceLocation != null) {
                        _mapController.move(_deviceLocation!, 14);
                      }
                    },
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all,
                    ),
                    onTap: (tapPosition, point) {
                      setState(() => _selected = point);
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.halisahakampusu.app',
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _selected,
                          width: 60,
                          height: 60,
                          child: const Icon(
                            Icons.location_pin,
                            size: 38,
                            color: Colors.red,
                          ),
                        ),
                        if (_deviceLocation != null &&
                            _deviceLocation != _selected)
                          Marker(
                            point: _deviceLocation!,
                            width: 40,
                            height: 40,
                            child: const Icon(
                              Icons.my_location,
                              color: Colors.blue,
                              size: 26,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                if (_locationError != null)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: Material(
                      elevation: 4,
                      borderRadius: BorderRadius.circular(8),
                      color: Theme.of(context).colorScheme.surface,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'GPS kullanılamadı: $_locationError. Haritadan konum seçebilirsiniz.',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
