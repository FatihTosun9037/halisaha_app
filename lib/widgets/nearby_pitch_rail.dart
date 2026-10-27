import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/nearby_pitch_search.dart';
import '../theme/app_theme.dart';
import '../utils/device_location.dart';
import 'app_card.dart';

class NearbyPitchRail extends StatefulWidget {
  const NearbyPitchRail({
    super.key,
    this.locate,
    this.loadPitches,
    this.scrollable = true,
  });

  final Future<LatLng> Function()? locate;
  final Future<List<NearbyPitch>> Function(LatLng origin)? loadPitches;

  /// Kendi kaydırmasını kullanır. Başka bir listenin içine konunca kapatılır.
  final bool scrollable;

  @override
  State<NearbyPitchRail> createState() => _NearbyPitchRailState();
}

class _NearbyPitchRailState extends State<NearbyPitchRail> {
  List<NearbyPitch> _pitches = const [];
  String? _error;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final origin = await (widget.locate ?? DeviceLocation.getCurrentLocation)();
      final pitches = await (widget.loadPitches ??
          (LatLng point) => NearbyPitchSearch().search(
            latitude: point.latitude,
            longitude: point.longitude,
          ))(origin);
      if (!mounted) return;
      setState(() => _pitches = pitches);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Yakınındaki sahalar',
                  style: TextStyle(
                    color: palette.text,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
              if (_error != null)
                TextButton(onPressed: _load, child: const Text('Yenile')),
            ],
          ),
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(_error!, style: TextStyle(color: palette.textSoft)),
          )
        else if (_pitches.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Bu çevrede saha bulunamadı. Konum iznini kontrol et.',
              style: TextStyle(color: palette.textSoft),
            ),
          )
        else if (widget.scrollable)
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: _pitches.length,
              separatorBuilder: (_, _) => const SizedBox(height: 4),
              itemBuilder: (context, index) {
                final pitch = _pitches[index];
                return _PitchTile(
                  pitch: pitch,
                  onTap: () => _openPitch(context, pitch),
                );
              },
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (final pitch in _pitches)
                  _PitchTile(
                    pitch: pitch,
                    onTap: () => _openPitch(context, pitch),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _openPitch(BuildContext context, NearbyPitch pitch) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _PitchSheet(pitch: pitch),
    );
  }
}

class _PitchTile extends StatelessWidget {
  const _PitchTile({required this.pitch, required this.onTap});

  final NearbyPitch pitch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    final location = pitch.area.trim();
    return AppCard(
      onTap: onTap,
      margin: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: palette.mintSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.stadium_outlined, color: palette.mint),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(pitch.name, style: text.titleMedium),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.place_outlined, size: 16, color: palette.muted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        location.isEmpty ? 'Konum ayrıntısı yok' : location,
                        style: text.bodyMedium?.copyWith(color: palette.text),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  formatDistance(pitch.distanceMeters),
                  style: text.labelLarge?.copyWith(
                    color: palette.mint,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: palette.muted),
        ],
      ),
    );
  }
}

class _PitchSheet extends StatelessWidget {
  const _PitchSheet({required this.pitch});

  final NearbyPitch pitch;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 180,
              child: _PitchMap(
                latitude: pitch.latitude,
                longitude: pitch.longitude,
                zoom: 16,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(pitch.name, style: text.titleLarge),
          const SizedBox(height: 6),
          Text(
            formatDistance(pitch.distanceMeters),
            style: text.titleMedium?.copyWith(color: palette.mint),
          ),
          if (pitch.area.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(pitch.area, style: text.bodyLarge),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _openMap(context),
            icon: const Icon(Icons.map_outlined),
            label: const Text('Haritada aç'),
          ),
        ],
      ),
    );
  }

  Future<void> _openMap(BuildContext context) async {
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${pitch.latitude},${pitch.longitude}',
    });
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Harita uygulaması açılamadı.')),
      );
    }
  }
}

class _PitchMap extends StatelessWidget {
  const _PitchMap({
    required this.latitude,
    required this.longitude,
    required this.zoom,
  });

  final double latitude;
  final double longitude;
  final double zoom;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(latitude, longitude);
    return IgnorePointer(
      child: FlutterMap(
        options: MapOptions(
          initialCenter: point,
          initialZoom: zoom,
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.none,
          ),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.halisahakampusu.app',
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: point,
                width: 36,
                height: 36,
                child: Icon(
                  Icons.location_pin,
                  color: context.palette.clay,
                  size: 32,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
