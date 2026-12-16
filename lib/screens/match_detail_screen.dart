import 'package:material_ui/material_ui.dart';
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
import '../widgets/list_group.dart';
import '../widgets/match_card.dart';
import '../widgets/rise_in.dart';
import '../widgets/scoreboard.dart';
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
    final before = _lineup;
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
      // Kaydedilemeyen dizilişi ekranda bırakma; sunucudaki hali geri yükle.
      setState(() => _lineup = before);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
      await _loadLineup();
    }
  }

  Future<void> _inviteFromContacts() async {
    String? raw;
    try {
      final contact = await FlutterNativeContactPicker().selectPhoneNumber();
      raw = contact?.selectedPhoneNumber ?? contact?.phoneNumbers?.firstOrNull;
    } catch (_) {
      // Web ve masaüstünde rehber eklentisi yoktur.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rehber bu cihazda açılamıyor.')),
      );
      return;
    }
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

  // Oyuncu kabul edene kadar kadroya girmez; bu yüzden yerel liste değişmez.
  Future<void> _addDiscoveredPlayer(PlayerProfile player) async {
    await _matches.invitePlayer(_match.id, player.id);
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
        if (!mounted) return;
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
        if (!mounted) return;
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
          avatarUrl: phones[player.id]?.avatarUrl,
          phoneNumber: phones[player.id]?.phoneNumber,
        ),
    ];
  }

  Widget _participantCard() {
    final currentUserId = _matches.currentUserId;
    final joined = _match.isJoinedBy(currentUserId);
    final organizer = _match.isOrganizedBy(currentUserId);
    final people = _listedPlayers();
    final palette = context.palette;
    final note = TextStyle(color: palette.textSoft);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(
          'Katılımcılar',
          trailing: Text(
            '${_match.joinedCount}/${_match.maxPlayers}',
            style: TextStyle(
              fontFamily: AppTheme.displayFont,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: palette.textSoft,
            ),
          ),
        ),
        if (!joined)
          Text(
            'Katılımcıların iletişim bilgileri maça katıldıktan sonra görünür.',
            style: note,
          )
        else if (_loadingContacts)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_contactError != null)
          Text(_contactError!, style: note)
        else if (people.isEmpty)
          Text('Henüz katılımcı bilgisi yok.', style: note)
        else
          for (var i = 0; i < people.length; i++)
            GroupedRow(
              index: i,
              count: people.length,
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              child: ListRow(
                leading: PersonAvatar(
                  name: people[i].displayName,
                  url: people[i].avatarUrl,
                  size: 40,
                ),
                title: people[i].displayName,
                subtitle: people[i].phoneNumber ?? 'Numara gizli',
                caption: people[i].id == _match.organizerId
                    ? const StatusBadge(
                        label: 'Organizatör',
                        tone: StatusTone.warning,
                      )
                    : null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (organizer && people[i].id != currentUserId)
                      IconButton(
                        tooltip: 'Kadrodan çıkar',
                        onPressed: _busy
                            ? null
                            : () => _removePlayer(people[i]),
                        icon: Icon(
                          Icons.person_remove_outlined,
                          color: palette.muted,
                        ),
                      ),
                    IconButton.filledTonal(
                      tooltip: 'Ara',
                      style: IconButton.styleFrom(
                        backgroundColor: palette.mintSoft,
                        foregroundColor: palette.mint,
                      ),
                      onPressed: people[i].phoneNumber == null
                          ? null
                          : () => _callPlayer(people[i].phoneNumber!),
                      icon: const Icon(Icons.call_outlined, size: 20),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  List<Widget> _infoRows() {
    final fee = _match.feePerPerson?.trim() ?? '';
    final needed = _match.neededPosition?.trim() ?? '';
    final rows = <(Widget, String, String)>[
      (
        const Icon(Icons.groups_outlined, size: 20),
        'Kadro',
        '${formatLabel(_match.format)}  ·  ${_match.maxPlayers} kişi',
      ),
      (
        const Icon(Icons.event_outlined, size: 20),
        'Tarih',
        formatMatchDate(_match.startsAt),
      ),
      (
        const Icon(Icons.public, size: 20),
        'Kimler görebilir',
        matchAudiences[_match.audience] ?? 'Genel',
      ),
      (
        const Icon(Icons.payments_outlined, size: 20),
        'Kişi başı',
        fee.isEmpty ? 'Belirtilmedi' : fee,
      ),
      if (needed.isNotEmpty)
        (const GoalMark(size: 20), 'Aranan mevki', needed),
    ];
    return [
      for (var i = 0; i < rows.length; i++)
        GroupedRow(
          index: i,
          count: rows.length,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          dividerIndent: 66,
          child: _InfoLine(icon: rows[i].$1, label: rows[i].$2, value: rows[i].$3),
        ),
    ];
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
          _MatchHeader(
            match: _match,
            onOpenMap: hasLocation ? _openMap : null,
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
                label: const Text('Rehberden davet et'),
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
          const SizedBox(height: 20),
          const SectionLabel('Maç bilgileri'),
          ..._infoRows(),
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
          const SectionLabel('Konum'),
          if (hasLocation && latLng != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.radius),
              child: SizedBox(
                height: 220,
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
                SimpleAttributionWidget(
                  source: const Text('OpenStreetMap katkıcıları'),
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: latLng,
                      width: 38,
                      height: 38,
                      // İğnenin ucu konuma gelsin; ortalanınca yukarıda kalır.
                      alignment: Alignment.topCenter,
                      child: Icon(
                        Icons.location_pin,
                        size: 38,
                        color: context.palette.gold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(AppTheme.radius),
              ),
              child: Text(
                'Bu rezervasyon için harita konumu seçilmemiş.',
                style: TextStyle(color: context.palette.textSoft),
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

/// Uygulama temasından bağımsız, her zaman gece renklerinde.
final ThemeData _nightTheme = AppTheme.dark;

/// Maçın skorbord paneli: büyük başlama saati, başlık, konum ve kadro doluluğu.
class _MatchHeader extends StatelessWidget {
  const _MatchHeader({required this.match, this.onOpenMap});

  final MatchListing match;
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _nightTheme,
      child: Builder(
        builder: (context) {
          final palette = context.palette;
          final text = Theme.of(context).textTheme;
          final status = matchStatus(match);
          final panel = BorderRadius.circular(AppTheme.panelRadius);
          // Zemin ayrı bir Hero: listedeki kartın zemini buraya büyüyerek
          // gelir. Başlık kendi Hero'suyla uçtuğu için iç içe değiller.
          return Stack(
            children: [
              Positioned.fill(
                child: Hero(
                  tag: matchCardHeroTag(match.id),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: panel,
                      border: Border.all(color: palette.line),
                    ),
                  ),
                ),
              ),
              ClipRRect(
                borderRadius: panel,
                child: CustomPaint(
              painter: PitchLinesPainter(
                color: palette.chalk.withValues(alpha: 0.07),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${formatLabel(match.format)}  ·  '
                            '${matchAudiences[match.audience] ?? 'Genel'}',
                            style: text.titleSmall?.copyWith(
                              color: palette.textSoft,
                            ),
                          ),
                        ),
                        StatusBadge(label: status.$1, tone: status.$2),
                      ],
                    ),
                    const SizedBox(height: 8),
                    KickoffClock(
                      when: match.startsAt,
                      size: 56,
                      color: palette.gold,
                    ),
                    const SizedBox(height: 16),
                    Hero(
                      tag: matchTitleHeroTag(match.id),
                      child: Material(
                        type: MaterialType.transparency,
                        child: Text(match.title, style: text.headlineSmall),
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: onOpenMap,
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Icon(
                              Icons.place_outlined,
                              size: 16,
                              color: palette.muted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                match.location,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodyMedium,
                              ),
                            ),
                            if (onOpenMap != null)
                              Icon(
                                Icons.open_in_new,
                                size: 16,
                                color: palette.mint,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    RosterMeter(
                      joined: match.joinedCount,
                      capacity: match.maxPlayers,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      match.spotsLeft > 0
                          ? '${match.spotsLeft} kişilik yer var'
                          : 'Kadro tamam',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Bilgi satırı: simge karosu | etiket | değer.
class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final Widget icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: palette.mintSoft,
            borderRadius: BorderRadius.circular(AppTheme.controlRadius),
          ),
          child: IconTheme(
            data: IconThemeData(color: palette.mint),
            child: Center(child: icon),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(child: Text(label, style: text.bodyMedium)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.titleSmall,
          ),
        ),
      ],
    );
  }
}
