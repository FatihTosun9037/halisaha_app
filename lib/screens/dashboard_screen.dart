import 'package:flutter/material.dart';

import '../data/match_repository.dart';
import '../data/repository_exception.dart';
import '../models/match_listing.dart';
import '../utils/date_format.dart';
import '../widgets/app_card.dart';
import '../widgets/design_system.dart';
import '../widgets/empty_state.dart';
import '../widgets/match_card.dart';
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
    try {
      final page = await _repository.listOpenMatches();
      if (!mounted) return;
      final matches = [...page.items]
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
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
          Text('Sıradaki maçların', style: text.headlineMedium),
          const SizedBox(height: 6),
          Text(
            'Tarihi, sahayı ve kadroyu tek bakışta gör.',
            style: text.bodyLarge?.copyWith(
              color: Theme.of(context).textTheme.bodyMedium?.color,
            ),
          ),
          const SizedBox(height: 20),
          const SectionLabel('Yaklaşan rezervasyonlar'),
          if (_loading)
            const SizedBox(height: 280, child: SkeletonList(count: 2))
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
            for (final match in upcoming)
              _UpcomingCard(match: match, onTap: () => _open(match)),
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
                label: 'Takım kur',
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

class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard({required this.match, required this.onTap});

  final MatchListing match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = matchStatus(match);
    final text = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          _DateBlock(when: match.startsAt),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(match.title, style: text.titleMedium),
                const SizedBox(height: 4),
                Text(
                  '${formatMatchClock(match.startsAt)} · ${match.location}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium,
                ),
                const SizedBox(height: 8),
                StatusBadge(label: status.$1, tone: status.$2),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DateBlock extends StatelessWidget {
  const _DateBlock({required this.when});

  final DateTime when;

  @override
  Widget build(BuildContext context) {
    const months = [
      'Oca',
      'Şub',
      'Mar',
      'Nis',
      'May',
      'Haz',
      'Tem',
      'Ağu',
      'Eyl',
      'Eki',
      'Kas',
      'Ara',
    ];
    final palette = Theme.of(context).colorScheme;
    return Container(
      width: 64,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: palette.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            '${when.day}',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: palette.primary,
            ),
          ),
          Text(
            months[when.month - 1],
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: palette.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
