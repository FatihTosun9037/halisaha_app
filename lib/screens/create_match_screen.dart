import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import '../data/field_repository.dart';
import '../data/match_repository.dart';
import '../data/nearby_pitch_search.dart';
import '../data/repository_exception.dart';
import '../models/field_venue.dart';
import '../models/match_listing.dart';
import '../widgets/app_card.dart';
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
  String? _dateError;

  @override
  void initState() {
    super.initState();
    _matches = widget._matchRepository ?? MatchRepository();
    _fields = widget._fieldRepository ?? FieldRepository();
    _titleController.addListener(_refreshDraft);
    _locationController.addListener(_refreshDraft);
    _feeController.addListener(_refreshDraft);
    _loadVenues();
  }

  void _refreshDraft() {
    if (mounted) setState(() {});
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

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _startsAt ?? now.add(const Duration(hours: 2));
    final date = await showDatePicker(
      context: context,
      locale: const Locale('tr', 'TR'),
      helpText: 'Tarih seç',
      cancelText: 'Vazgeç',
      confirmText: 'Tamam',
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final previous = _startsAt;
    setState(() {
      _startsAt = DateTime(
        date.year,
        date.month,
        date.day,
        previous?.hour ?? 20,
        previous?.minute ?? 0,
      );
      _dateError = null;
    });
  }

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final time = await showTimePicker(
      context: context,
      helpText: 'Saat seç',
      cancelText: 'Vazgeç',
      confirmText: 'Tamam',
      hourLabelText: 'Saat',
      minuteLabelText: 'Dakika',
      initialTime: TimeOfDay.fromDateTime(
        _startsAt ?? now.add(const Duration(hours: 2)),
      ),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
    if (time == null || !mounted) return;
    final base = _startsAt ?? DateTime(now.year, now.month, now.day);
    var candidate = DateTime(
      base.year,
      base.month,
      base.day,
      time.hour,
      time.minute,
    );
    if (_startsAt == null && !candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    setState(() {
      _startsAt = candidate;
      _dateError = null;
    });
  }

  void _applyHour(int hour) {
    final now = DateTime.now();
    final base = _startsAt ?? DateTime(now.year, now.month, now.day);
    var candidate = DateTime(base.year, base.month, base.day, hour);
    if (_startsAt == null && !candidate.isAfter(now)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    setState(() {
      _startsAt = candidate;
      _dateError = null;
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
      final registered = _venues
          .where(
            (venue) =>
                venue.isOpen &&
                venue.latitude != null &&
                venue.longitude != null,
          )
          .map(
            (venue) => NearbyPitch(
              name: venue.name,
              area: venue.location,
              latitude: venue.latitude!,
              longitude: venue.longitude!,
              distanceMeters: distanceMeters(
                here.latitude,
                here.longitude,
                venue.latitude!,
                venue.longitude!,
              ),
            ),
          );
      final merged = mergePitches([...pitches, ...registered]);
      if (!mounted) return;
      if (merged.isEmpty) {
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
        _nearby = merged;
        _applyPitch(merged.first);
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
      setState(() => _dateError = 'Tarih ve saati seçin.');
      return;
    }
    if (!_startsAt!.isAfter(DateTime.now())) {
      setState(() => _dateError = 'Geçmiş bir saat seçilemez.');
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

  Widget _choiceTile({
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: context.palette.sky,
      borderRadius: BorderRadius.circular(AppTheme.controlRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.controlRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: context.palette.mint),
                  const SizedBox(width: 6),
                  Text(label, style: TextStyle(color: context.palette.muted)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                value,
                style: TextStyle(
                  color: context.palette.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(label, style: TextStyle(color: context.palette.muted)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: context.palette.text,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final startsAt = _startsAt;
    final selectedVenue = _locationController.text;
    return Scaffold(
      appBar: AppBar(title: const Text('Yeni rezervasyon')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            AppCard(
              margin: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('Etkinlik'),
                  _labeledField(
                    'Etkinlik tipi',
                    DropdownButtonFormField<String>(
                      key: ValueKey('audience-$_audience'),
                      initialValue: _audience,
                      items: [
                        for (final entry in matchAudiences.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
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
                      decoration: const InputDecoration(
                        hintText: 'Örn. Akşam maçı',
                      ),
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (text.length < 3) return 'En az 3 karakter yazın.';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            AppCard(
              margin: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('Saha ve zaman'),
                  if (_venues.isNotEmpty) ...[
                    SizedBox(
                      height: 96,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _venues.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final venue = _venues[index];
                          final label = '${venue.name} — ${venue.location}';
                          final selected = selectedVenue == label;
                          return Material(
                            color: selected
                                ? context.palette.mintSoft
                                : context.palette.sky,
                            borderRadius: BorderRadius.circular(
                              AppTheme.controlRadius,
                            ),
                            child: InkWell(
                              onTap: () => setState(() => _applyVenue(venue)),
                              borderRadius: BorderRadius.circular(
                                AppTheme.controlRadius,
                              ),
                              child: SizedBox(
                                width: 180,
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        venue.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        venue.location,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: context.palette.muted,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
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
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _choiceTile(
                          label: 'Tarih',
                          value: startsAt == null
                              ? 'Seç'
                              : formatMatchDay(startsAt),
                          icon: Icons.calendar_today_outlined,
                          onTap: _pickDate,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _choiceTile(
                          label: 'Saat',
                          value: startsAt == null
                              ? 'Seç'
                              : formatMatchClock(startsAt),
                          icon: Icons.schedule_rounded,
                          onTap: _pickTime,
                        ),
                      ),
                    ],
                  ),
                  if (_dateError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _dateError!,
                      style: TextStyle(
                        color: context.palette.danger,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'Sık kullanılan saatler',
                    style: TextStyle(
                      color: context.palette.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Öneridir. Sahanın dolu saatleri bu listede görünmez.',
                    style: TextStyle(
                      color: context.palette.muted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final hour in [18, 19, 20, 21, 22, 23])
                        ChoiceChip(
                          label: Text('${hour.toString().padLeft(2, '0')}:00'),
                          selected:
                              startsAt != null &&
                              startsAt.hour == hour &&
                              startsAt.minute == 0,
                          onSelected: (_) => _applyHour(hour),
                          selectedColor: context.palette.mint,
                          labelStyle: TextStyle(
                            color:
                                startsAt != null &&
                                    startsAt.hour == hour &&
                                    startsAt.minute == 0
                                ? context.palette.onMint
                                : context.palette.text,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            AppCard(
              margin: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                      onChanged: (value) =>
                          setState(() => _neededPosition = value),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _labeledField(
                    'Kişi başı ücret (isteğe bağlı)',
                    TextFormField(
                      controller: _feeController,
                      decoration: const InputDecoration(
                        hintText: 'Örn. 150 TL',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            AppCard(
              margin: const EdgeInsets.only(bottom: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle('Özet'),
                  _summaryRow(
                    'Başlık',
                    _titleController.text.trim().isEmpty
                        ? 'Henüz yok'
                        : _titleController.text.trim(),
                  ),
                  _summaryRow(
                    'Saha',
                    _locationController.text.trim().isEmpty
                        ? 'Henüz yok'
                        : _locationController.text.trim(),
                  ),
                  _summaryRow(
                    'Zaman',
                    startsAt == null ? 'Seçilmedi' : formatMatchDate(startsAt),
                  ),
                  _summaryRow(
                    'Kadro',
                    '${formatLabel(_format)} · ${matchAudiences[_audience] ?? 'Genel'}',
                  ),
                  _summaryRow(
                    'Ücret',
                    _feeController.text.trim().isEmpty
                        ? 'Belirtilmedi'
                        : _feeController.text.trim(),
                  ),
                ],
              ),
            ),
            FilledButton(
              onPressed: _saving || _resolvingAddress ? null : _submit,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_saving || _resolvingAddress) ...[
                    SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Text(
                    _saving
                        ? 'Kaydediliyor...'
                        : _resolvingAddress
                        ? 'Adres bulunuyor...'
                        : 'Rezervasyonu kaydet',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
