import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/nearby_pitch_search.dart';
import '../theme/app_theme.dart';
import '../utils/device_location.dart';

class NearbyPitchRail extends StatefulWidget {
  const NearbyPitchRail({super.key, this.locate, this.loadPitches});

  final Future<LatLng> Function()? locate;
  final Future<List<NearbyPitch>> Function(LatLng origin)? loadPitches;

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
        SizedBox(
          height: 168,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(_error!, style: TextStyle(color: palette.textSoft)),
                )
              : _pitches.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Bu çevrede saha bulunamadı. Konum iznini kontrol et.',
                    style: TextStyle(color: palette.textSoft),
                  ),
                )
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _pitches.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final pitch = _pitches[index];
                    return _PitchTile(
                      pitch: pitch,
                      onTap: () => _openPitch(context, pitch),
                    );
                  },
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
    return SizedBox(
      width: 156,
      child: Material(
        color: palette.surface,
        elevation: 1,
        shadowColor: palette.shadow,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(
                height: 88,
                width: double.infinity,
                child: _PitchCover(),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pitch.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatDistance(pitch.distanceMeters),
                        style: text.labelLarge?.copyWith(
                          color: palette.mint,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (pitch.area.isNotEmpty)
                        Text(
                          pitch.area,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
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

class _PitchCover extends StatelessWidget {
  const _PitchCover();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return CustomPaint(
      painter: _PitchCoverPainter(
        grass: palette.mintDeep,
        line: palette.onDeep.withValues(alpha: 0.85),
        mark: palette.clay,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _PitchCoverPainter extends CustomPainter {
  const _PitchCoverPainter({
    required this.grass,
    required this.line,
    required this.mark,
  });

  final Color grass;
  final Color line;
  final Color mark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = grass);
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final field = Rect.fromLTWH(10, 10, size.width - 20, size.height - 20);
    canvas.drawRect(field, stroke);
    canvas.drawLine(
      Offset(size.width / 2, field.top),
      Offset(size.width / 2, field.bottom),
      stroke,
    );
    canvas.drawCircle(field.center, 12, stroke);
    canvas.drawCircle(field.center, 2.2, Paint()..color = line);
    canvas.drawCircle(
      Offset(field.center.dx, field.top + 8),
      5,
      Paint()..color = mark,
    );
  }

  @override
  bool shouldRepaint(covariant _PitchCoverPainter oldDelegate) {
    return oldDelegate.grass != grass ||
        oldDelegate.line != line ||
        oldDelegate.mark != mark;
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
