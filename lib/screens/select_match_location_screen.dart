import 'package:material_ui/material_ui.dart';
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
  // Kullanıcı haritaya dokunduysa geç gelen GPS sonucu seçimini ezmez.
  bool _touched = false;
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
      final follow = widget.initialLocation == null && !_touched;
      setState(() {
        _deviceLocation = location;
        if (follow) _selected = location;
        _isLocating = false;
      });
      if (follow && _mapReady) _mapController.move(location, 14);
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
      // Harita hemen açılır; GPS sonucu gelince konuma kayar.
      body: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter:
                        widget.initialLocation ?? _deviceLocation ?? _selected,
                    initialZoom: 14,
                    onMapReady: () {
                      _mapReady = true;
                      if (widget.initialLocation == null &&
                          _deviceLocation != null) {
                        _mapController.move(_deviceLocation!, 14);
                      }
                    },
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all,
                    ),
                    onTap: (tapPosition, point) {
                      setState(() {
                        _touched = true;
                        _selected = point;
                      });
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.halisahakampusu.app',
                    ),
                    SimpleAttributionWidget(
                      source: const Text('OpenStreetMap katkıcıları'),
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _selected,
                          width: 38,
                          height: 38,
                          // İğnenin ucu seçilen noktaya gelsin.
                          alignment: Alignment.topCenter,
                          child: Icon(
                            Icons.location_pin,
                            size: 38,
                            color: Theme.of(context).colorScheme.error,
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
                if (_isLocating)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(minHeight: 3),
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
