import 'package:flutter/material.dart';

import '../models/match_listing.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';
import 'app_card.dart';
import 'design_system.dart';

class MatchCard extends StatelessWidget {
  const MatchCard({
    super.key,
    required this.match,
    required this.currentUserId,
    this.busy = false,
    this.wide = false,
    this.onJoin,
    this.onLeave,
    this.onDelete,
    this.onTap,
  });

  final MatchListing match;
  final String? currentUserId;
  final bool busy;
  final bool wide;
  final VoidCallback? onJoin;
  final VoidCallback? onLeave;
  final VoidCallback? onDelete;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final joined = match.isJoinedBy(currentUserId);
    final organizer = match.isOrganizedBy(currentUserId);
    final text = Theme.of(context).textTheme;
    final status = matchStatus(match);

    final title = Hero(
      tag: matchTitleHeroTag(match.id),
      child: Material(
        type: MaterialType.transparency,
        child: Text(match.title, style: text.titleMedium),
      ),
    );

    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (organizer)
          IconButton(
            tooltip: 'İlanı sil',
            icon: const Icon(Icons.delete_outline, color: Color(0xFFC24141)),
            onPressed: busy ? null : onDelete,
          ),
        _ActionButton(
          busy: busy,
          joined: joined,
          organizer: organizer,
          canJoin: match.isOpen && !joined,
          onJoin: onJoin,
          onLeave: onLeave,
        ),
      ],
    );

    return AppCard(
      onTap: onTap,
      child: wide
          ? Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      title,
                      const SizedBox(height: 4),
                      Text(
                        '${formatLabel(match.format)} · ${matchAudiences[match.audience] ?? 'Genel'}',
                        style: text.bodyMedium,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(formatMatchDay(match.startsAt), style: text.bodyLarge),
                      Text(
                        formatMatchClock(match.startsAt),
                        style: text.bodyMedium,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    match.location,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyLarge?.copyWith(color: context.palette.text),
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(label: status.$1, tone: status.$2),
                const SizedBox(width: 8),
                actions,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: title),
                    const SizedBox(width: 8),
                    StatusBadge(label: status.$1, tone: status.$2),
                  ],
                ),
                const SizedBox(height: 12),
                _Fact(
                  icon: Icons.calendar_today_outlined,
                  text:
                      '${formatMatchDay(match.startsAt)} · ${formatMatchClock(match.startsAt)}',
                ),
                const SizedBox(height: 6),
                _Fact(icon: Icons.stadium_outlined, text: match.location),
                const SizedBox(height: 8),
                Text(
                  '${formatLabel(match.format)} · ${matchAudiences[match.audience] ?? 'Genel'} · ${match.spotsLeft} açık yer',
                  style: text.bodyMedium,
                ),
                if (match.neededPosition != null &&
                    match.neededPosition!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('Aranan: ${match.neededPosition}', style: text.bodyMedium),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        match.feePerPerson == null || match.feePerPerson!.isEmpty
                            ? 'Ücret belirtilmedi'
                            : 'Kişi başı ${match.feePerPerson}',
                        style: text.titleMedium?.copyWith(
                          color: context.palette.clay,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    actions,
                  ],
                ),
              ],
            ),
    );
  }
}

(String, StatusTone) matchStatus(MatchListing match) {
  if (match.status == 'cancelled') {
    return ('İptal edildi', StatusTone.danger);
  }
  if (match.status == 'completed' || !match.startsAt.isAfter(DateTime.now())) {
    return ('Tamamlandı', StatusTone.neutral);
  }
  if (match.spotsLeft <= 0) return ('Dolu', StatusTone.warning);
  if (match.status == 'open') return ('Aktif', StatusTone.positive);
  return ('Beklemede', StatusTone.warning);
}

String matchTitleHeroTag(String matchId) => 'match-title-$matchId';

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: context.palette.muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: context.palette.text,
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.busy,
    required this.joined,
    required this.organizer,
    required this.canJoin,
    this.onJoin,
    this.onLeave,
  });

  final bool busy;
  final bool joined;
  final bool organizer;
  final bool canJoin;
  final VoidCallback? onJoin;
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return const SizedBox.square(
        dimension: 28,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }

    if (joined && !organizer) {
      return TextButton(onPressed: onLeave, child: const Text('Ayrıl'));
    }

    if (joined && organizer) {
      return const StatusBadge(label: 'Organizatör', tone: StatusTone.neutral);
    }

    return FilledButton(
      style: FilledButton.styleFrom(
        visualDensity: VisualDensity.compact,
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      onPressed: canJoin ? onJoin : null,
      child: const Text('Maça Katıl'),
    );
  }
}
