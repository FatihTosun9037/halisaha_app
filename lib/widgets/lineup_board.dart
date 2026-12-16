import 'package:material_ui/material_ui.dart';

import '../models/lineup_slot.dart';
import '../models/pitch_template.dart';
import '../theme/app_theme.dart';

class LineupBoard extends StatelessWidget {
  const LineupBoard({
    super.key,
    required this.format,
    required this.slots,
    required this.editable,
    this.onChanged,
  });

  final String format;
  final List<LineupSlot> slots;
  final bool editable;
  final ValueChanged<List<LineupSlot>>? onChanged;

  @override
  Widget build(BuildContext context) {
    final roles = pitchTemplate(format);
    final taken = playersByRole(roles, slots);
    final lines = lineupLines(format, slots);
    final compact = format == '11v11';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Katılan oyuncular',
          style: TextStyle(
            color: context.palette.text,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        _Bench(
          players: slots,
          editable: editable,
          onClear: editable
              ? (userId) {
                  onChanged?.call(clearPlacement(slots: slots, userId: userId));
                }
              : null,
        ),
        const SizedBox(height: 12),
        AspectRatio(
          aspectRatio: 2 / 3,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: context.palette.mintDeep,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: _PitchMarks(
                        line: AppPalette.night.chalk.withValues(alpha: 0.55),
                      ),
                    ),
                    for (final role in roles)
                      _RoleMarker(
                        role: role,
                        player: taken[role.id],
                        width: constraints.maxWidth,
                        height: constraints.maxHeight,
                        compact: compact,
                        editable: editable,
                        onAccept: (userId) {
                          onChanged?.call(
                            placeOnRole(
                              slots: slots,
                              roles: roles,
                              userId: userId,
                              role: role,
                            ),
                          );
                        },
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        for (final side in const ['Ev sahibi', 'Rakip']) ...[
          Text(
            side,
            style: TextStyle(
              color: context.palette.text,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          for (final line in lines.where((item) => item.side == side))
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                '${line.role}: ${line.player}',
                style: TextStyle(
                  color: line.player == 'Boş'
                      ? context.palette.textSoft
                      : context.palette.text,
                ),
              ),
            ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _Bench extends StatelessWidget {
  const _Bench({
    required this.players,
    required this.editable,
    required this.onClear,
  });

  final List<LineupSlot> players;
  final bool editable;
  final ValueChanged<String>? onClear;

  @override
  Widget build(BuildContext context) {
    return DragTarget<String>(
      onAcceptWithDetails: onClear == null
          ? null
          : (details) => onClear!(details.data),
      builder: (context, candidate, rejected) {
        return DecoratedBox(
          decoration: BoxDecoration(
            color: candidate.isEmpty
                ? context.palette.surface
                : context.palette.mintSoft,
            borderRadius: BorderRadius.circular(AppTheme.controlRadius),
            border: Border.all(color: context.palette.line),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: players.isEmpty
                ? Text(
                    'Henüz katılan oyuncu yok.',
                    style: TextStyle(color: context.palette.textSoft),
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final slot in players)
                        _PlayerToken(
                          slot: slot,
                          editable: editable,
                          compact: false,
                        ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class _RoleMarker extends StatelessWidget {
  const _RoleMarker({
    required this.role,
    required this.player,
    required this.width,
    required this.height,
    required this.compact,
    required this.editable,
    required this.onAccept,
  });

  final PitchRole role;
  final LineupSlot? player;
  final double width;
  final double height;
  final bool compact;
  final bool editable;
  final ValueChanged<String> onAccept;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 28.0 : 36.0;
    return Positioned(
      left: (role.x * width - size / 2).clamp(0, width - size),
      top: (role.y * height - size / 2).clamp(0, height - size),
      child: DragTarget<String>(
        onAcceptWithDetails: editable
            ? (details) => onAccept(details.data)
            : null,
        builder: (context, candidate, rejected) {
          final highlighted = candidate.isNotEmpty;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (player == null)
                _EmptySpot(
                  label: role.shortLabel,
                  size: size,
                  highlighted: highlighted,
                )
              else
                _PlayerToken(
                  slot: player!,
                  editable: editable,
                  compact: compact,
                  caption: role.shortLabel,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _EmptySpot extends StatelessWidget {
  const _EmptySpot({
    required this.label,
    required this.size,
    required this.highlighted,
  });

  final String label;
  final double size;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: highlighted ? Colors.white24 : Colors.black26,
        border: Border.all(color: Colors.white70),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white,
          fontSize: size < 32 ? 8 : 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _PlayerToken extends StatelessWidget {
  const _PlayerToken({
    required this.slot,
    required this.editable,
    required this.compact,
    this.caption,
  });

  final LineupSlot slot;
  final bool editable;
  final bool compact;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final initial = slot.label.isEmpty ? '?' : slot.label[0].toUpperCase();
    final avatar = CircleAvatar(
      radius: compact ? 12 : 16,
      // Saha zemini her temada koyu yeşil; üstündeki oyuncu sarı durur.
      backgroundColor: caption != null
          ? AppPalette.night.gold
          : context.palette.mint,
      child: Text(
        initial,
        style: TextStyle(
          color: caption != null
              ? AppPalette.night.onMint
              : context.palette.onMint,
          fontWeight: FontWeight.w800,
          fontSize: compact ? 11 : 14,
        ),
      ),
    );
    final chip = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        avatar,
        if (caption != null)
          Text(
            caption!,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          )
        else
          Text(
            slot.label,
            style: TextStyle(color: context.palette.text, fontSize: 12),
          ),
      ],
    );

    if (!editable) return chip;
    return Draggable<String>(
      data: slot.userId,
      feedback: Material(color: Colors.transparent, child: avatar),
      childWhenDragging: Opacity(opacity: 0.35, child: chip),
      child: chip,
    );
  }
}

class _PitchMarks extends StatelessWidget {
  const _PitchMarks({required this.line});

  final Color line;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _PitchPainter(line: line));
  }
}

class _PitchPainter extends CustomPainter {
  const _PitchPainter({required this.line});

  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = line.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect((Offset.zero & size).deflate(8), paint);
    canvas.drawLine(
      Offset(8, size.height / 2),
      Offset(size.width - 8, size.height / 2),
      paint,
    );
    canvas.drawCircle(Offset(size.width / 2, size.height / 2), 28, paint);
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(size.width / 2, 18),
        width: size.width * 0.42,
        height: 28,
      ),
      paint,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height - 18),
        width: size.width * 0.42,
        height: 28,
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _PitchPainter oldDelegate) =>
      oldDelegate.line != line;
}
