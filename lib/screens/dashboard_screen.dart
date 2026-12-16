import 'package:material_ui/material_ui.dart';

import '../data/match_repository.dart';
import '../data/repository_exception.dart';
import '../models/match_invite.dart';
import '../models/match_listing.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';
import '../widgets/app_card.dart';
import '../widgets/design_system.dart';
import '../widgets/empty_state.dart';
import '../widgets/list_group.dart';
import '../widgets/match_card.dart';
import '../widgets/rise_in.dart';
import '../widgets/scoreboard.dart';
import 'match_detail_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    this.repository,
    this.refreshToken = 0,
    required this.onCreate,
    required this.onOpenReservations,
    required this.onOpenCalendar,
    required this.onOpenFields,
    required this.onOpenPlayers,
  });

  final MatchRepository? repository;
  final int refreshToken;
  final VoidCallback onCreate;
  final VoidCallback onOpenReservations;
  final VoidCallback onOpenCalendar;
  final VoidCallback onOpenFields;
  final VoidCallback onOpenPlayers;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final MatchRepository _repository;
  List<MatchListing> _matches = const [];
  List<MatchInvite> _invites = const [];
  String? _answeringInvite;
  var _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? MatchRepository();
    _load();
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _matches.isEmpty;
      _error = null;
    });
    _loadInvites();
    try {
      final page = await _repository.listOpenMatches();
      if (!mounted) return;
      // Kullanıcının kendi maçları önce, sonra diğer açık maçlar; her grup
      // kendi içinde tarihe göre.
      final me = _repository.currentUserId;
      int own(MatchListing m) => m.isJoinedBy(me) || m.isOrganizedBy(me) ? 0 : 1;
      final matches = [...page.items]
        ..sort((a, b) {
          final byOwner = own(a).compareTo(own(b));
          return byOwner != 0 ? byOwner : a.startsAt.compareTo(b.startsAt);
        });
      setState(() {
        _matches = matches;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = userVisibleError(error);
        _loading = false;
      });
    }
  }

  // Davet listesi ana listeden bağımsızdır; düşerse yalnızca bölüm gizlenir.
  Future<void> _loadInvites() async {
    try {
      final invites = await _repository.listMyInvites();
      if (mounted) setState(() => _invites = invites);
    } catch (_) {
      if (mounted) setState(() => _invites = const []);
    }
  }

  Future<void> _answerInvite(MatchInvite invite, {required bool accept}) async {
    if (_answeringInvite != null) return;
    setState(() => _answeringInvite = invite.matchId);
    try {
      if (accept) {
        await _repository.acceptInvite(invite.matchId);
      } else {
        await _repository.declineInvite(invite.matchId);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept
                ? '${invite.title} kadrosuna katıldın.'
                : 'Davet reddedildi.',
          ),
        ),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(userVisibleError(error))));
    } finally {
      if (mounted) setState(() => _answeringInvite = null);
    }
  }

  Future<void> _open(MatchListing match) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => MatchDetailScreen(match: match)),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final upcoming = _matches.take(3).toList();
    final text = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Text('Sıradaki maçlar', style: text.headlineMedium),
          const SizedBox(height: 18),
          if (_invites.isNotEmpty) ...[
            const SectionLabel('Maç davetlerin'),
            for (final invite in _invites)
              _InviteCard(
                invite: invite,
                busy: _answeringInvite == invite.matchId,
                enabled: _answeringInvite == null,
                onAccept: () => _answerInvite(invite, accept: true),
                onDecline: () => _answerInvite(invite, accept: false),
              ),
            const SizedBox(height: 12),
          ],
          const SectionLabel('Yaklaşan rezervasyonlar'),
          if (_loading)
            const SkeletonList(
              count: 2,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
            )
          else if (_error != null)
            EmptyState(
              icon: Icons.cloud_off_outlined,
              title: 'Liste açılamadı',
              message: _error!,
              action: FilledButton(
                onPressed: _load,
                child: const Text('Yeniden dene'),
              ),
            )
          else if (upcoming.isEmpty)
            EmptyState(
              icon: Icons.event_available_outlined,
              title: 'Yaklaşan rezervasyon yok',
              message: 'Yeni bir maç planlayarak saha ve saati ayır.',
              action: FilledButton.icon(
                onPressed: widget.onCreate,
                icon: const Icon(Icons.add),
                label: const Text('Yeni rezervasyon'),
              ),
            )
          else ...[
            RiseIn(
              index: 0,
              child: _NextMatchPanel(
                match: upcoming.first,
                onTap: () => _open(upcoming.first),
              ),
            ),
            for (var i = 1; i < upcoming.length; i++)
              RiseIn(
                index: i,
                child: _UpcomingCard(
                  match: upcoming[i],
                  index: i - 1,
                  count: upcoming.length - 1,
                  onTap: () => _open(upcoming[i]),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: widget.onOpenReservations,
                child: const Text('Tüm rezervasyonlar'),
              ),
            ),
          ],
          const SizedBox(height: 8),
          const SectionLabel('Hızlı işlemler'),
          QuickActionGrid(
            actions: [
              QuickAction(
                icon: Icons.add_rounded,
                label: 'Yeni rezervasyon',
                onTap: widget.onCreate,
              ),
              QuickAction(
                icon: Icons.stadium_outlined,
                label: 'Saha bul',
                onTap: widget.onOpenFields,
              ),
              QuickAction(
                icon: Icons.groups_outlined,
                label: 'Oyuncu bul',
                onTap: widget.onOpenPlayers,
              ),
              QuickAction(
                icon: Icons.calendar_month_rounded,
                label: 'Takvimi gör',
                onTap: widget.onOpenCalendar,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({
    required this.invite,
    required this.busy,
    required this.enabled,
    required this.onAccept,
    required this.onDecline,
  });

  final MatchInvite invite;
  final bool busy;
  final bool enabled;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 72,
                child: KickoffClock(when: invite.startsAt, size: 24),
              ),
              Container(width: 1, height: 44, color: context.palette.line),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(invite.title, style: text.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      invite.location,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${invite.organizerName} seni davet etti',
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Kabul edersen maçtaki oyuncular telefonunu görebilir '
            '(profildeki görünürlük ayarına göre).',
            style: text.bodySmall,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: enabled ? onDecline : null,
                child: const Text('Reddet'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: enabled ? onAccept : null,
                child: busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Kabul et'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard({
    required this.match,
    required this.index,
    required this.count,
    required this.onTap,
  });

  final MatchListing match;
  final int index;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = matchStatus(match);
    final text = Theme.of(context).textTheme;
    return GroupedRow(
      index: index,
      count: count,
      onTap: onTap,
      dividerIndent: 102,
      child: Row(
        children: [
          SizedBox(width: 72, child: KickoffClock(when: match.startsAt, size: 24)),
          Container(width: 1, height: 40, color: context.palette.line),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  match.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  match.location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusBadge(label: status.$1, tone: status.$2),
        ],
      ),
    );
  }
}

/// Bugün / Yarın / gün adı.
String _relativeDay(DateTime when) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(when.year, when.month, when.day);
  final diff = day.difference(today).inDays;
  if (diff == 0) return 'Bugün';
  if (diff == 1) return 'Yarın';
  return formatMatchDay(when).split(',').first;
}

/// Uygulama temasından bağımsız, her zaman gece renklerinde duran skorbord.
final ThemeData _nightTheme = AppTheme.dark;

/// Sıradaki maç: sayfanın tek gösterişli öğesi. Silik saha çizgileri üstünde
/// büyük başlama saati, altında saha ve kadro doluluğu.
class _NextMatchPanel extends StatelessWidget {
  const _NextMatchPanel({required this.match, required this.onTap});

  final MatchListing match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _nightTheme,
      child: Builder(
        builder: (context) {
          final palette = context.palette;
          final text = Theme.of(context).textTheme;
          final status = matchStatus(match);
          const radius = BorderRadius.all(
            Radius.circular(AppTheme.panelRadius),
          );
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: palette.surface,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: BorderSide(color: palette.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                splashColor: palette.mint.withValues(alpha: 0.08),
                highlightColor: palette.mint.withValues(alpha: 0.04),
                child: CustomPaint(
                  painter: PitchLinesPainter(
                    color: palette.chalk.withValues(alpha: 0.07),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _relativeDay(match.startsAt),
                                style: text.titleSmall?.copyWith(
                                  color: palette.textSoft,
                                ),
                              ),
                            ),
                            StatusBadge(label: status.$1, tone: status.$2),
                          ],
                        ),
                        const SizedBox(height: 6),
                        KickoffClock(
                          when: match.startsAt,
                          size: 64,
                          color: palette.gold,
                          subColor: palette.textSoft,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          match.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.headlineSmall,
                        ),
                        const SizedBox(height: 6),
                        Row(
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
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodyMedium,
                              ),
                            ),
                          ],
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
            ),
          );
        },
      ),
    );
  }
}
