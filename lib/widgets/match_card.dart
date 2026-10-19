import 'package:flutter/material.dart';

import '../models/match_listing.dart';
import '../theme/app_theme.dart';
import '../utils/date_format.dart';
import 'app_card.dart';

class MatchCard extends StatelessWidget {
  const MatchCard({
    super.key,
    required this.match,
    required this.currentUserId,
    this.busy = false,
    this.onJoin,
    this.onLeave,
    this.onDelete,
    this.onTap,
  });

  final MatchListing match;
  final String? currentUserId;
  final bool busy;
  final VoidCallback? onJoin;
  final VoidCallback? onLeave;
  final VoidCallback? onDelete;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final joined = match.isJoinedBy(currentUserId);
    final organizer = match.isOrganizedBy(currentUserId);

    final text = Theme.of(context).textTheme;

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Hero(
                  tag: matchTitleHeroTag(match.id),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Text(match.title, style: text.titleMedium),
                  ),
                ),
              ),
              Chip(label: Text('${match.spotsLeft} açık yer')),
            ],
          ),
          const SizedBox(height: 8),
          _MetaRow(
            icon: Icons.groups_outlined,
            text:
                '${formatLabel(match.format)} • ${matchAudiences[match.audience] ?? 'Genel'}',
          ),
          const SizedBox(height: 4),
          _MetaRow(icon: Icons.place_outlined, text: match.location),
          const SizedBox(height: 4),
          _MetaRow(
            icon: Icons.calendar_today,
            text: formatMatchDate(match.startsAt),
          ),
          if (match.neededPosition != null &&
              match.neededPosition!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            _MetaRow(
              icon: Icons.sports,
              text: 'Aranan: ${match.neededPosition}',
            ),
          ],
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                match.feePerPerson == null || match.feePerPerson!.isEmpty
                    ? 'Ücret belirtilmedi'
                    : 'Kişi başı: ${match.feePerPerson}',
                style: text.titleMedium?.copyWith(color: context.palette.clay),
              ),
              Row(
                children: [
                  if (organizer)
                    IconButton(
                      tooltip: 'İlanı sil',
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                      ),
                      onPressed: onDelete,
                    ),
                  const SizedBox(width: 8),
                  _ActionButton(
                    busy: busy,
                    joined: joined,
                    organizer: organizer,
                    canJoin: match.isOpen && !joined,
                    onJoin: onJoin,
                    onLeave: onLeave,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String matchTitleHeroTag(String matchId) => 'match-title-$matchId';

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: context.palette.muted, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: TextStyle(color: context.palette.muted)),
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
      return Text(
        'Organizatör',
        style: TextStyle(color: context.palette.muted, fontWeight: FontWeight.w700),
      );
    }

    return ElevatedButton(
      onPressed: canJoin ? onJoin : null,
      child: const Text('Maça Katıl'),
    );
  }
}
