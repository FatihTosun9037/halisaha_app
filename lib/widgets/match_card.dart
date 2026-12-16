import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/match_listing.dart';
import '../theme/app_theme.dart';
import 'app_card.dart';
import 'design_system.dart';
import 'rolling_text.dart';
import 'scoreboard.dart';

/// Maç ilanı. Solda skorbord saati, sağda ne ve nerede; altta kadro
/// doluluğu ve eylem. Saat ile içerik arasındaki dikey çizgi saha çizgisidir.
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
    final palette = context.palette;
    final joined = match.isJoinedBy(currentUserId);
    final organizer = match.isOrganizedBy(currentUserId);
    final text = Theme.of(context).textTheme;
    final status = matchStatus(match);
    final past = status.$2 == StatusTone.neutral ||
        status.$2 == StatusTone.danger;

    final title = Hero(
      tag: matchTitleHeroTag(match.id),
      child: Material(
        type: MaterialType.transparency,
        child: Text(
          match.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: text.titleMedium?.copyWith(fontSize: 17),
        ),
      ),
    );

    final meta = <String>[
      formatLabel(match.format),
      matchAudiences[match.audience] ?? 'Genel',
    ].join('  ·  ');

    final fee = match.feePerPerson == null || match.feePerPerson!.trim().isEmpty
        ? null
        : 'Kişi başı ${match.feePerPerson}';

    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (organizer)
          IconButton(
            tooltip: 'Rezervasyonu sil',
            icon: Icon(Icons.delete_outline, color: palette.danger),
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

    final clock = KickoffClock(
      when: match.startsAt,
      size: wide ? 30 : 28,
      color: past ? palette.muted : palette.mint,
    );

    final meter = RosterMeter(
      joined: match.joinedCount,
      capacity: match.maxPlayers,
    );

    if (wide) {
      return AppCard(
        onTap: onTap,
        heroTag: matchCardHeroTag(match.id),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            SizedBox(width: 92, child: clock),
            _ChalkDivider.vertical(height: 48),
            const SizedBox(width: 16),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  const SizedBox(height: 4),
                  Text(meta, style: text.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: _Fact(icon: Icons.place_outlined, text: match.location),
            ),
            const SizedBox(width: 12),
            SizedBox(width: 140, child: meter),
            const SizedBox(width: 16),
            StatusBadge(label: status.$1, tone: status.$2),
            const SizedBox(width: 8),
            actions,
          ],
        ),
      );
    }

    final needed = match.neededPosition?.trim();

    final card = AppCard(
      onTap: onTap,
      heroTag: matchCardHeroTag(match.id),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 78, child: clock),
                  _ChalkDivider.vertical(),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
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
                        const SizedBox(height: 8),
                        _Fact(
                          icon: Icons.place_outlined,
                          text: match.location,
                        ),
                        const SizedBox(height: 4),
                        Text(meta, style: text.bodySmall),
                        if (needed != null && needed.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _NeededPosition(position: needed),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(height: 1, color: palette.line),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                meter,
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: fee == null
                          ? Text('Ücret belirtilmedi', style: text.bodySmall)
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: RollingText(
                                fee,
                                style: text.titleSmall?.copyWith(
                                  color: palette.clay,
                                ),
                              ),
                            ),
                    ),
                    actions,
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return _SwipeActions(
      match: match,
      joined: joined,
      organizer: organizer,
      busy: busy,
      onJoin: onJoin,
      onLeave: onLeave,
      onDelete: onDelete,
      child: card,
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

/// Kartın zemini detay sayfasının üst paneline uçar.
String matchCardHeroTag(String matchId) => 'match-card-$matchId';

/// Kartı sağa kaydır: maça katıl (katıldıysan ayrıl). Sola kaydır:
/// organizatörsen sil. Eşik geçilince eylem çalışır, kart yerine döner.
class _SwipeActions extends StatelessWidget {
  const _SwipeActions({
    required this.match,
    required this.joined,
    required this.organizer,
    required this.busy,
    required this.child,
    this.onJoin,
    this.onLeave,
    this.onDelete,
  });

  final MatchListing match;
  final bool joined;
  final bool organizer;
  final bool busy;
  final Widget child;
  final VoidCallback? onJoin;
  final VoidCallback? onLeave;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final VoidCallback? rightAction = busy || organizer
        ? null
        : joined
        ? onLeave
        : (match.isOpen ? onJoin : null);
    final VoidCallback? leftAction = busy || !organizer ? null : onDelete;

    if (rightAction == null && leftAction == null) return child;

    final DismissDirection direction;
    if (rightAction != null && leftAction != null) {
      direction = DismissDirection.horizontal;
    } else if (rightAction != null) {
      direction = DismissDirection.startToEnd;
    } else {
      direction = DismissDirection.endToStart;
    }

    final right = _SwipeBackground(
      color: joined ? palette.gold : palette.mint,
      icon: joined ? Icons.logout_rounded : Icons.sports_soccer,
      label: joined ? 'Ayrıl' : 'Maça katıl',
      alignment: Alignment.centerLeft,
    );
    final left = _SwipeBackground(
      color: palette.danger,
      icon: Icons.delete_outline_rounded,
      label: 'Sil',
      alignment: Alignment.centerRight,
    );

    return Dismissible(
      key: ValueKey('swipe-${match.id}'),
      direction: direction,
      dismissThresholds: const {
        DismissDirection.startToEnd: 0.3,
        DismissDirection.endToStart: 0.3,
      },
      background: rightAction != null ? right : left,
      secondaryBackground: rightAction != null && leftAction != null
          ? left
          : null,
      confirmDismiss: (dir) async {
        HapticFeedback.mediumImpact();
        if (dir == DismissDirection.startToEnd) {
          rightAction?.call();
        } else {
          leftAction?.call();
        }
        // Kart listeden silinmez; liste güncellenince kendisi değişir.
        return false;
      },
      child: child,
    );
  }
}

class _SwipeBackground extends StatelessWidget {
  const _SwipeBackground({
    required this.color,
    required this.icon,
    required this.label,
    required this.alignment,
  });

  final Color color;
  final IconData icon;
  final String label;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final foreground =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : context.palette.ink;
    final items = [
      Icon(icon, color: foreground),
      const SizedBox(width: 8),
      Text(
        label,
        style: TextStyle(
          fontFamily: AppTheme.displayFont,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 22),
      alignment: alignment,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppTheme.radius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: alignment == Alignment.centerLeft
            ? items
            : items.reversed.toList(),
      ),
    );
  }
}

class _ChalkDivider extends StatelessWidget {
  const _ChalkDivider.vertical({this.height});

  final double? height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: height,
      margin: const EdgeInsets.only(right: 0),
      color: context.palette.line,
    );
  }
}

class _NeededPosition extends StatelessWidget {
  const _NeededPosition({required this.position});

  final String position;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.gold.withValues(alpha: 0.5)),
      ),
      child: Text(
        '$position aranıyor',
        style: TextStyle(
          fontFamily: AppTheme.bodyFont,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: palette.gold,
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 16, color: context.palette.muted),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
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
    final duration = context.reduceMotion ? Duration.zero : AppMotion.fast;
    final Widget child;
    if (busy) {
      child = const SizedBox(
        key: ValueKey('busy'),
        width: 40,
        height: 40,
        child: Center(
          child: SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    } else if (joined && !organizer) {
      child = OutlinedButton(
        key: const ValueKey('leave'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
        onPressed: onLeave,
        child: const Text('Ayrıl'),
      );
    } else if (joined && organizer) {
      child = const StatusBadge(
        key: ValueKey('organizer'),
        label: 'Organizatör',
        tone: StatusTone.neutral,
      );
    } else {
      child = FilledButton(
        key: const ValueKey('join'),
        style: FilledButton.styleFrom(
          visualDensity: VisualDensity.compact,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
        onPressed: canJoin ? onJoin : null,
        child: const Text('Maça katıl'),
      );
    }
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: AppMotion.enter,
      switchOutCurve: AppMotion.exit,
      child: child,
    );
  }
}
