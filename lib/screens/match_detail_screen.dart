import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/match_repository.dart';
import '../data/profile_repository.dart';
import '../data/repository_exception.dart';
import '../models/lineup_slot.dart';
import '../models/pitch_template.dart';
import '../models/match_listing.dart';
import '../models/player_position.dart';
import '../models/player_profile.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';
import '../utils/phone_number.dart';
import '../widgets/design_system.dart';
import '../widgets/lineup_board.dart';
import '../widgets/match_card.dart';
import '../widgets/rise_in.dart';
import '../widgets/pitch_badge.dart';
import 'match_chat_screen.dart';
import 'player_explore_screen.dart';

class MatchDetailScreen extends StatefulWidget {
  const MatchDetailScreen({
    super.key,
    required this.match,
    this.matchRepository,
    this.profileRepository,
  });

  final MatchListing match;
  final MatchRepository? matchRepository;
  final ProfileRepository? profileRepository;

  @override
  State<MatchDetailScreen> createState() => _MatchDetailScreenState();
}

class _MatchDetailScreenState extends State<MatchDetailScreen> {
  late MatchListing _match;
  late final MatchRepository _matches;
  late final ProfileRepository _profiles;
  List<PlayerProfile> _contacts = const [];
  List<({String id, String label})> _roster = const [];
  List<LineupSlot> _lineup = const [];
  String? _contactError;
  bool _loadingContacts = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _match = widget.match;
    _matches = widget.matchRepository ?? MatchRepository();
    _profiles = widget.profileRepository ?? ProfileRepository();
    if (_match.isJoinedBy(_matches.currentUserId)) _loadRoom();
  }

  Future<void> _loadRoom() async {
    await _loadContacts();
    if (!mounted) return;
    await _loadLineup();
  }

  Future<void> _loadContacts() async {
    setState(() {
      _loadingContacts = true;
      _contactError = null;
    });
    try {
      final contacts = await _profiles.fetchMatchContacts(_match.id);
      if (!mounted) return;
      setState(() => _contacts = contacts);
    } catch (error) {
      if (mounted) setState(() => _contactError = userVisibleError(error));
    } finally {
      if (mounted) setState(() => _loadingContacts = false);
    }
  }

  Future<void> _loadLineup() async {
    try {
      final members = await _matches.listRoster(_match.id);
      final saved = await _matches.listLineup(_match.id);
      if (!mounted) return;
      final players = mergeRoster(
        members: members,
        contacts: [
          for (final player in _contacts)
            (id: player.id, label: player.displayName),
        ],
      );
      setState(() {
        _roster = players;
        if (players.isNotEmpty) {
          _match = _match.copyWith(
            participantIds: [for (final player in players) player.id],
          );
        }
        _lineup = mergeLineup(players: players, saved: saved);
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    }
  }

  Future<void> _changeLineup(List<LineupSlot> next) async {
    final previous = {for (final slot in _lineup) slot.userId: slot};
    setState(() => _lineup = next);
    try {
      for (final slot in next) {
        final before = previous[slot.userId];
        if (before != null &&
            before.x == slot.x &&
            before.y == slot.y &&
            before.side == slot.side) {
          continue;
        }
        if (isPlaced(slot)) {
          await _matches.saveLineupSlot(matchId: _match.id, slot: slot);
        } else if (before != null && isPlaced(before)) {
          await _matches.clearLineupSlot(
            matchId: _match.id,
            userId: slot.userId,
          );
        }
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    }
  }

  Future<void> _inviteFromContacts() async {
    final contact = await FlutterNativeContactPicker().selectPhoneNumber();
    final raw =
        contact?.selectedPhoneNumber ?? contact?.phoneNumbers?.firstOrNull;
    if (raw == null || raw.trim().isEmpty) return;
    final phone = normalizePhoneNumber(raw);
    if (phone == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bu numarayı +90 biçimine çeviremedim.')),
      );
      return;
    }

    setState(() => _busy = true);
    try {
      await _matches.inviteByPhone(_match.id, phone);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Davet kaydedildi.')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _findPlayer() async {
    final position = _match.neededPosition?.trim() ?? '';
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: Text(
              isPlayerPosition(position) ? '$position ara' : 'Oyuncu bul',
            ),
          ),
          body: PlayerExploreScreen(
            initialPosition: isPlayerPosition(position) ? position : '',
            memberIds: _match.participantIds.toSet(),
            onAdd: _addDiscoveredPlayer,
          ),
        ),
      ),
    );
  }

  Future<void> _addDiscoveredPlayer(PlayerProfile player) async {
    await _matches.addPlayer(_match.id, player.id);
    if (!mounted) return;
    setState(() {
      _match = _match.copyWith(
        participantIds: [..._match.participantIds, player.id],
      );
    });
    await _loadRoom();
  }

  Future<void> _removePlayer(PlayerProfile player) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${player.displayName} çıksın mı?'),
        content: const Text('Oyuncu kadrodan ve taktik tahtasından silinir.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Çıkar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await _matches.removePlayer(_match.id, player.id);
      if (!mounted) return;
      setState(() {
        _match = _match.copyWith(
          participantIds: _match.participantIds
              .where((id) => id != player.id)
              .toList(),
        );
      });
      await _loadRoom();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleParticipation() async {
    final userId = _matches.currentUserId;
    if (userId == null || _busy || _match.isOrganizedBy(userId)) return;

    setState(() => _busy = true);
    try {
      if (_match.isJoinedBy(userId)) {
        await _matches.leaveMatch(_match.id);
        setState(() {
          _match = _match.copyWith(
            participantIds: _match.participantIds
                .where((participantId) => participantId != userId)
                .toList(),
          );
          _contacts = const [];
        });
      } else {
        await _matches.joinMatch(_match.id);
        setState(() {
          _match = _match.copyWith(
            participantIds: [..._match.participantIds, userId],
          );
        });
        await _loadRoom();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openMap() async {
    final query = _match.latitude != null && _match.longitude != null
        ? '${_match.latitude},${_match.longitude}'
        : _match.location;
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Harita uygulaması açılamadı.')),
      );
    }
  }

  Future<void> _callPlayer(String phoneNumber) async {
    final uri = Uri(scheme: 'tel', path: phoneNumber);
    if (!await launchUrl(uri) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Telefon uygulaması açılamadı.')),
      );
    }
  }

  List<PlayerProfile> _listedPlayers() {
    final phones = {for (final player in _contacts) player.id: player};
    final source = _roster.isNotEmpty
        ? _roster
        : [
            for (final player in _contacts)
              (id: player.id, label: player.displayName),
          ];
    return [
      for (final player in source)
        PlayerProfile(
          id: player.id,
          displayName: player.label,
          phoneNumber: phones[player.id]?.phoneNumber,
        ),
    ];
  }

  Widget _participantCard() {
    final currentUserId = _matches.currentUserId;
    final joined = _match.isJoinedBy(currentUserId);
    final organizer = _match.isOrganizedBy(currentUserId);
    final people = _listedPlayers();

    return Card(
      color: context.palette.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Katılımcılar',
              style: TextStyle(
                color: context.palette.text,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            if (!joined)
              Text(
                'Katılımcıların iletişim bilgileri maça katıldıktan sonra görünür.',
                style: TextStyle(color: context.palette.textSoft),
              )
            else if (_loadingContacts)
              const Center(child: CircularProgressIndicator())
            else if (_contactError != null)
              Text(
                _contactError!,
                style: TextStyle(color: context.palette.textSoft),
              )
            else if (people.isEmpty)
              Text(
                'Henüz katılımcı bilgisi yok.',
                style: TextStyle(color: context.palette.textSoft),
              )
            else
              ...people.map(
                (player) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: context.palette.mint,
                    child: Text(
                      player.displayName.isEmpty
                          ? '?'
                          : player.displayName[0].toUpperCase(),
                      style: TextStyle(color: context.palette.onMint),
                    ),
                  ),
                  title: Text(player.displayName),
                  subtitle: Text(player.phoneNumber ?? 'Numara gizli'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (organizer && player.id != currentUserId)
                        IconButton(
                          tooltip: 'Kadrodan çıkar',
                          onPressed: _busy ? null : () => _removePlayer(player),
                          icon: const Icon(Icons.person_remove_outlined),
                        ),
                      IconButton(
                        tooltip: 'Ara',
                        onPressed: player.phoneNumber == null
                            ? null
                            : () => _callPlayer(player.phoneNumber!),
                        icon: const Icon(Icons.call_outlined),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = _matches.currentUserId;
    final joined = _match.isJoinedBy(currentUserId);
    final organizer = _match.isOrganizedBy(currentUserId);
    final hasLocation = _match.latitude != null && _match.longitude != null;
    final latLng = hasLocation
        ? LatLng(_match.latitude!, _match.longitude!)
        : null;

    return Scaffold(
      appBar: AppBar(title: Text(_match.title), leading: const BackButton()),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: context.palette.surface,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Hero(
                    tag: matchTitleHeroTag(_match.id),
                    child: Material(
                      type: MaterialType.transparency,
                      child: Text(
                        _match.title,
                        style: TextStyle(
                          color: context.palette.text,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  StatusBadge(
                    label: matchStatus(_match).$1,
                    tone: matchStatus(_match).$2,
                  ),
                  const SizedBox(height: 12),
                  _InfoRow(
                    icon: Icons.place,
                    label: _match.location,
                    onTap: _openMap,
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.calendar_today,
                    label: formatMatchDate(_match.startsAt),
                  ),
                  const SizedBox(height: 8),
                  if (_match.neededPosition != null &&
                      _match.neededPosition!.trim().isNotEmpty)
                    _InfoRow(
                      mark: const GoalMark(size: 18),
                      label: 'Aranan pozisyon: ${_match.neededPosition}',
                    ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.groups,
                    label:
                        '${formatLabel(_match.format)} • ${_match.joinedCount}/${_match.maxPlayers} oyuncu • ${_match.spotsLeft} boş yer',
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.public,
                    label: matchAudiences[_match.audience] ?? 'Genel',
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.payments,
                    label:
                        _match.feePerPerson == null ||
                            _match.feePerPerson!.isEmpty
                        ? 'Ücret belirtilmedi'
                        : 'Kişi başı ücret: ${_match.feePerPerson}',
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed:
                          _busy || organizer || (!joined && !_match.isOpen)
                          ? null
                          : _toggleParticipation,
                      icon: _busy
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              organizer
                                  ? Icons.verified_user_outlined
                                  : joined
                                  ? Icons.event_busy
                                  : Icons.group_add,
                            ),
                      label: Text(
                        _busy
                            ? 'İşleniyor...'
                            : organizer
                            ? 'Organizatör'
                            : joined
                            ? 'Maçtan ayrıl'
                            : _match.isOpen
                            ? 'Maça katıl • ${_match.spotsLeft} yer kaldı'
                            : 'Kontenjan dolu',
                      ),
                    ),
                  ),
                  if (organizer) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _busy || !_match.isOpen ? null : _findPlayer,
                        icon: const Icon(Icons.person_search),
                        label: Text(
                          isPlayerPosition(_match.neededPosition)
                              ? '${_match.neededPosition} ara'
                              : 'Boş pozisyon için oyuncu bul',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _inviteFromContacts,
                        icon: const Icon(Icons.contact_page_outlined),
                        label: const Text('Rehberden oyuncu ekle'),
                      ),
                    ),
                  ],
                  if (joined || organizer) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => MatchChatScreen(
                                matchId: _match.id,
                                matchTitle: _match.title,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: const Text('Sohbet'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (joined && _lineup.isNotEmpty)
            RiseIn(
              index: 0,
              kind: MotionKind.pop,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  Text(
                    organizer
                        ? 'Oyuncuyu bir pozisyon belirtecine bırak. Diziliş herkese yazıyla da görünür.'
                        : 'Diziliş',
                    style: TextStyle(color: context.palette.textSoft),
                  ),
                  const SizedBox(height: 8),
                  LineupBoard(
                    format: _match.format,
                    slots: _lineup,
                    editable: organizer,
                    onChanged: _changeLineup,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          RiseIn(index: 1, kind: MotionKind.rise, child: _participantCard()),
          const SizedBox(height: 16),
          if (hasLocation && latLng != null)
            Card(
              color: context.palette.surface,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  height: 260,
                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: latLng,
                      initialZoom: 14,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.none,
                      ),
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
                            point: latLng,
                            width: 60,
                            height: 60,
                            child: const Icon(
                              Icons.location_pin,
                              size: 38,
                              color: Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Card(
              color: context.palette.surface,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Bu ilan için harita konumu seçilmemiş.',
                  style: TextStyle(color: context.palette.textSoft),
                ),
              ),
            ),
          if (hasLocation) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _openMap,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Haritada aç'),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({this.icon, this.mark, required this.label, this.onTap});

  final IconData? icon;
  final Widget? mark;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            mark ??
                Icon(
                  icon ?? Icons.circle,
                  color: context.palette.muted,
                  size: 18,
                ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: context.palette.muted),
              ),
            ),
            if (onTap != null)
              Icon(Icons.open_in_new, color: context.palette.mint, size: 16),
          ],
        ),
      ),
    );
  }
}
