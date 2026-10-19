import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../data/field_repository.dart';
import '../data/match_repository.dart';
import '../data/nearby_pitch_search.dart';
import '../data/repository_exception.dart';
import '../models/field_venue.dart';
import '../models/match_listing.dart';
import '../widgets/player_position_field.dart';
import '../theme/app_theme.dart';
import '../utils/device_location.dart';
import '../utils/date_format.dart';
import '../utils/location_address.dart';
import 'select_match_location_screen.dart';

class CreateMatchScreen extends StatefulWidget {
  const CreateMatchScreen({
    super.key,
    this._matchRepository,
    this._fieldRepository,
  });

  final MatchRepository? _matchRepository;
  final FieldRepository? _fieldRepository;

  @override
  State<CreateMatchScreen> createState() => _CreateMatchScreenState();
}

class _CreateMatchScreenState extends State<CreateMatchScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _locationController = TextEditingController();
  final _feeController = TextEditingController();
  String? _neededPosition;
  String _format = '7v7';
  String _audience = 'public';

  late final MatchRepository _matches;
  late final FieldRepository _fields;
  final NearbyPitchSearch _pitchSearch = NearbyPitchSearch();

  DateTime? _startsAt;
  double? _latitude;
  double? _longitude;
  List<FieldVenue> _venues = const [];
  List<NearbyPitch> _nearby = const [];
  bool _saving = false;
  bool _gettingLocation = false;
  bool _findingNearest = false;
  bool _resolvingAddress = false;

  @override
  void initState() {
    super.initState();
    _matches = widget._matchRepository ?? MatchRepository();
    _fields = widget._fieldRepository ?? FieldRepository();
    _loadVenues();
  }

  Future<void> _loadVenues() async {
    try {
      final venues = <FieldVenue>[];
      var offset = 0;
      while (venues.length < 100) {
        final page = await _fields.listFields(offset: offset);
        venues.addAll(page.items);
        if (!page.hasMore || page.items.isEmpty) break;
        offset += page.items.length;
      }
      if (!mounted) return;
      setState(() => _venues = venues);
    } catch (_) {
      // Saha listesi olmadan da serbest konum yazılabilir.
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _feeController.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      locale: const Locale('tr', 'TR'),
      helpText: 'Tarih seç',
      cancelText: 'Vazgeç',
      confirmText: 'Tamam',
      initialDate: now.add(const Duration(hours: 2)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      helpText: 'Saat seç',
      cancelText: 'Vazgeç',
      confirmText: 'Tamam',
      hourLabelText: 'Saat',
      minuteLabelText: 'Dakika',
      initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 2))),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
    if (time == null || !mounted) return;

    setState(() {
      _startsAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _pickLocation() async {
    final selected = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => SelectMatchLocationScreen(
          initialLocation: _latitude != null && _longitude != null
              ? LatLng(_latitude!, _longitude!)
              : null,
        ),
      ),
    );

    if (selected == null || !mounted) return;

    await _applyLocation(selected);
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _gettingLocation = true);
    try {
      final location = await DeviceLocation.getCurrentLocation();
      if (!mounted) return;
      await _applyLocation(location);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _gettingLocation = false);
    }
  }

  Future<void> _applyLocation(LatLng location) async {
    setState(() {
      _latitude = location.latitude;
      _longitude = location.longitude;
      _locationController.clear();
      _resolvingAddress = true;
    });
    try {
      final address = await LocationAddress.fromCoordinates(location);
      if (!mounted) return;
      if (address == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Adres bulunamadı. Konumu açıklayarak yazın.'),
          ),
        );
        return;
      }
      setState(() => _locationController.text = address);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Adres alınamadı. Konumu açıklayarak yazın.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _resolvingAddress = false);
    }
  }

  Future<void> _pickNearestField() async {
    setState(() => _findingNearest = true);
    try {
      final here = await DeviceLocation.getCurrentLocation();
      final pitches = await _pitchSearch.search(
        latitude: here.latitude,
        longitude: here.longitude,
      );
      if (!mounted) return;
      if (pitches.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Bu çevrede saha bulunamadı. Konumu yazarak girebilirsin.',
            ),
          ),
        );
        setState(() => _nearby = const []);
        return;
      }
      setState(() {
        _nearby = pitches;
        _applyPitch(pitches.first);
      });
    } on DeviceLocationException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } on NearbyPitchException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _findingNearest = false);
    }
  }

  void _applyPitch(NearbyPitch pitch) {
    _locationController.text = pitch.area.isEmpty
        ? pitch.name
        : '${pitch.name} — ${pitch.area}';
    _latitude = pitch.latitude;
    _longitude = pitch.longitude;
  }

  void _applyVenue(FieldVenue venue) {
    _locationController.text = '${venue.name} — ${venue.location}';
    _latitude = venue.latitude;
    _longitude = venue.longitude;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_startsAt == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Maç tarihini seçin.')));
      return;
    }

    setState(() => _saving = true);
    try {
      await _matches.createMatch(
        CreateMatchInput(
          title: _titleController.text.trim(),
          startsAt: _startsAt!,
          location: _locationController.text.trim(),
          format: _format,
          audience: _audience,
          neededPosition: _neededPosition,
          feePerPerson: _feeController.text.trim().isEmpty
              ? null
              : _feeController.text.trim(),
          latitude: _latitude,
          longitude: _longitude,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      child: Text(
        title,
        style: TextStyle(
          color: context.palette.text,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _labeledField(String label, Widget field) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            label,
            style: TextStyle(
              color: context.palette.text,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Semantics(label: label, child: field),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Etkinlik oluştur')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          children: [
            _sectionTitle('Etkinlik bilgileri'),
            _labeledField(
              'Etkinlik tipi',
              DropdownButtonFormField<String>(
                key: ValueKey('audience-$_audience'),
                initialValue: _audience,
                items: [
                  for (final entry in matchAudiences.entries)
                    DropdownMenuItem(value: entry.key, child: Text(entry.value)),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _audience = value);
                },
              ),
            ),
            const SizedBox(height: 16),
            _labeledField(
              'Başlık',
              TextFormField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Örn. Akşam maçı'),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.length < 3) return 'En az 3 karakter yazın.';
                  return null;
                },
              ),
            ),
            const SizedBox(height: 16),
            _sectionTitle('Konum ve zaman'),
            if (_venues.isNotEmpty) ...[
              _labeledField(
                'Kayıtlı saha',
                DropdownButtonFormField<String>(
                  initialValue: '',
                  decoration: const InputDecoration(hintText: 'Saha seçin'),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Serbest konum yaz'),
                    ),
                    ..._venues.map(
                      (venue) => DropdownMenuItem(
                        value: '${venue.name} — ${venue.location}',
                        child: Text('${venue.name} — ${venue.location}'),
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    if (value == null || value.isEmpty) return;
                    FieldVenue? venue;
                    for (final item in _venues) {
                      if ('${item.name} — ${item.location}' == value) {
                        venue = item;
                        break;
                      }
                    }
                    setState(() {
                      if (venue == null) {
                        _locationController.text = value;
                        _latitude = null;
                        _longitude = null;
                      } else {
                        _applyVenue(venue);
                      }
                    });
                  },
                ),
              ),
              const SizedBox(height: 16),
            ],
            _labeledField(
              'Konum / saha',
              TextFormField(
                controller: _locationController,
                decoration: const InputDecoration(
                  hintText: 'Adres veya saha adı',
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.length < 2) return 'Konum girin.';
                  return null;
                },
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _findingNearest ? null : _pickNearestField,
                icon: _findingNearest
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.near_me_outlined),
                label: const Text('En yakın sahayı seç'),
              ),
            ),
            if (_nearby.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final pitch in _nearby)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.stadium_outlined),
                  title: Text(pitch.name),
                  subtitle: Text(
                    pitch.area.isEmpty
                        ? formatDistance(pitch.distanceMeters)
                        : '${pitch.area} • ${formatDistance(pitch.distanceMeters)}',
                  ),
                  onTap: () => setState(() => _applyPitch(pitch)),
                ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _gettingLocation ? null : _useCurrentLocation,
                icon: _gettingLocation
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
                label: const Text('Mevcut Konumumu Kullan'),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _pickLocation,
                icon: const Icon(Icons.map_outlined),
                label: Text(
                  _latitude == null || _longitude == null
                      ? 'Haritadan konum seç'
                      : 'Konum değiştir',
                ),
              ),
            ),
            if (_latitude != null && _longitude != null) ...[
              const SizedBox(height: 8),
              Text(
                _resolvingAddress
                    ? 'Seçilen konumun adresi bulunuyor...'
                    : 'Seçilen adres: ${_locationController.text.isEmpty ? 'Adres girilmedi' : _locationController.text}',
                style: TextStyle(color: context.palette.textSoft),
              ),
            ],
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              leading: Icon(Icons.event, color: context.palette.clay),
              title: const Text('Maç tarihi ve saati'),
              subtitle: Text(
                _startsAt == null
                    ? 'Henüz seçilmedi'
                    : formatMatchDate(_startsAt!),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: _pickDateTime,
            ),
            const SizedBox(height: 8),
            _sectionTitle('Kadro ve ücret'),
            _labeledField(
              'Kadro',
              DropdownButtonFormField<String>(
                key: ValueKey('format-$_format'),
                initialValue: _format,
                items: [
                  for (final entry in matchFormats.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(
                        '${formatLabel(entry.key)} • ${entry.value} kişi',
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _format = value);
                },
              ),
            ),
            const SizedBox(height: 16),
            _labeledField(
              'Aranan mevki (isteğe bağlı)',
              PlayerPositionField(
                value: _neededPosition,
                emptyLabel: 'Fark etmez',
                onChanged: (value) => setState(() => _neededPosition = value),
              ),
            ),
            const SizedBox(height: 16),
            _labeledField(
              'Kişi başı ücret (isteğe bağlı)',
              TextFormField(
                controller: _feeController,
                decoration: const InputDecoration(hintText: 'Örn. 150 TL'),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving || _resolvingAddress ? null : _submit,
              child: Text(
                _saving
                    ? 'Kaydediliyor...'
                    : _resolvingAddress
                    ? 'Adres bulunuyor...'
                    : 'Etkinliği yayınla',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
