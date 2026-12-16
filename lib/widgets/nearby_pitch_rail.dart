import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/nearby_pitch_search.dart';
import '../data/repository_exception.dart';
import '../theme/app_theme.dart';
import '../utils/device_location.dart';
import 'design_system.dart';
import 'list_group.dart';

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
      setState(() => _error = userVisibleError(error));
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
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: SectionLabel(
            'Yakınındaki sahalar',
            trailing: _error == null
                ? null
                : TextButton(onPressed: _load, child: const Text('Yenile')),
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
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: _pitches.length,
              itemBuilder: (context, index) {
                final pitch = _pitches[index];
                return _PitchTile(
                  pitch: pitch,
                  index: index,
                  count: _pitches.length,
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
                for (var i = 0; i < _pitches.length; i++)
                  _PitchTile(
                    pitch: _pitches[i],
                    index: i,
                    count: _pitches.length,
                    onTap: () => _openPitch(context, _pitches[i]),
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
  const _PitchTile({
    required this.pitch,
    required this.index,
    required this.count,
    required this.onTap,
  });

  final NearbyPitch pitch;
  final int index;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final location = pitch.area.trim();
    return GroupedRow(
      index: index,
      count: count,
      onTap: onTap,
      child: ListRow(
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: palette.mintSoft,
            borderRadius: BorderRadius.circular(AppTheme.controlRadius),
          ),
          child: Icon(Icons.near_me_outlined, color: palette.mint, size: 22),
        ),
        title: pitch.name,
        subtitle: location.isEmpty ? 'Konum ayrıntısı yok' : location,
        trailing: ValueBlock(
          value: formatDistance(pitch.distanceMeters),
          unit: 'uzakta',
          color: palette.mint,
        ),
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
          SimpleAttributionWidget(
            source: const Text('OpenStreetMap katkıcıları'),
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: point,
                width: 32,
                height: 32,
                alignment: Alignment.topCenter,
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
