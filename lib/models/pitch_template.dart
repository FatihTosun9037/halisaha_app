import 'dart:math' as math;

import 'lineup_slot.dart';

class PitchRole {
  const PitchRole({
    required this.id,
    required this.label,
    required this.shortLabel,
    required this.side,
    required this.x,
    required this.y,
  });

  final String id;
  final String label;
  final String shortLabel;
  final String side;
  final double x;
  final double y;
}

class LineupLine {
  const LineupLine({
    required this.side,
    required this.role,
    required this.player,
  });

  final String side;
  final String role;
  final String player;
}

const snapDistance = 0.07;

List<PitchRole> pitchTemplate(String format) {
  final home = switch (format) {
    '5v5' => _five,
    '6v6' => _six,
    '8v8' => _eight,
    '11v11' => _eleven,
    _ => _seven,
  };
  return [
    for (final role in home) role,
    for (final role in home)
      PitchRole(
        id: 'away-${role.id.substring(5)}',
        label: role.label,
        shortLabel: role.shortLabel,
        side: 'away',
        x: role.x,
        y: 1 - role.y,
      ),
  ];
}

const _five = [
  PitchRole(id: 'home-gk', label: 'Kaleci', shortLabel: 'KL', side: 'home', x: 0.50, y: 0.90),
  PitchRole(id: 'home-lb', label: 'Sol bek', shortLabel: 'SB', side: 'home', x: 0.30, y: 0.76),
  PitchRole(id: 'home-rb', label: 'Sağ bek', shortLabel: 'SĞ', side: 'home', x: 0.70, y: 0.76),
  PitchRole(id: 'home-lf', label: 'Sol forvet', shortLabel: 'SF', side: 'home', x: 0.32, y: 0.62),
  PitchRole(id: 'home-rf', label: 'Sağ forvet', shortLabel: 'SĞF', side: 'home', x: 0.68, y: 0.62),
];

const _six = [
  PitchRole(id: 'home-gk', label: 'Kaleci', shortLabel: 'KL', side: 'home', x: 0.50, y: 0.90),
  PitchRole(id: 'home-lb', label: 'Sol bek', shortLabel: 'SB', side: 'home', x: 0.30, y: 0.78),
  PitchRole(id: 'home-rb', label: 'Sağ bek', shortLabel: 'SĞ', side: 'home', x: 0.70, y: 0.78),
  PitchRole(id: 'home-lm', label: 'Sol orta', shortLabel: 'SO', side: 'home', x: 0.32, y: 0.66),
  PitchRole(id: 'home-rm', label: 'Sağ orta', shortLabel: 'SĞO', side: 'home', x: 0.68, y: 0.66),
  PitchRole(id: 'home-st', label: 'Forvet', shortLabel: 'FV', side: 'home', x: 0.50, y: 0.56),
];

const _seven = [
  PitchRole(id: 'home-gk', label: 'Kaleci', shortLabel: 'KL', side: 'home', x: 0.50, y: 0.90),
  PitchRole(id: 'home-lb', label: 'Sol bek', shortLabel: 'SB', side: 'home', x: 0.28, y: 0.78),
  PitchRole(id: 'home-rb', label: 'Sağ bek', shortLabel: 'SĞ', side: 'home', x: 0.72, y: 0.78),
  PitchRole(id: 'home-lw', label: 'Sol kanat', shortLabel: 'SK', side: 'home', x: 0.18, y: 0.66),
  PitchRole(id: 'home-cm', label: 'Orta saha', shortLabel: 'OS', side: 'home', x: 0.50, y: 0.66),
  PitchRole(id: 'home-rw', label: 'Sağ kanat', shortLabel: 'SĞK', side: 'home', x: 0.82, y: 0.66),
  PitchRole(id: 'home-st', label: 'Forvet', shortLabel: 'FV', side: 'home', x: 0.50, y: 0.56),
];

const _eight = [
  PitchRole(id: 'home-gk', label: 'Kaleci', shortLabel: 'KL', side: 'home', x: 0.50, y: 0.90),
  PitchRole(id: 'home-lb', label: 'Sol bek', shortLabel: 'SB', side: 'home', x: 0.22, y: 0.78),
  PitchRole(id: 'home-cb', label: 'Stoper', shortLabel: 'ST', side: 'home', x: 0.50, y: 0.78),
  PitchRole(id: 'home-rb', label: 'Sağ bek', shortLabel: 'SĞ', side: 'home', x: 0.78, y: 0.78),
  PitchRole(id: 'home-lw', label: 'Sol kanat', shortLabel: 'SK', side: 'home', x: 0.22, y: 0.66),
  PitchRole(id: 'home-cm', label: 'Orta saha', shortLabel: 'OS', side: 'home', x: 0.50, y: 0.66),
  PitchRole(id: 'home-rw', label: 'Sağ kanat', shortLabel: 'SĞK', side: 'home', x: 0.78, y: 0.66),
  PitchRole(id: 'home-st', label: 'Forvet', shortLabel: 'FV', side: 'home', x: 0.50, y: 0.56),
];

const _eleven = [
  PitchRole(id: 'home-gk', label: 'Kaleci', shortLabel: 'KL', side: 'home', x: 0.50, y: 0.92),
  PitchRole(id: 'home-lb', label: 'Sol bek', shortLabel: 'SB', side: 'home', x: 0.14, y: 0.80),
  PitchRole(id: 'home-lcb', label: 'Sol stoper', shortLabel: 'SS', side: 'home', x: 0.38, y: 0.80),
  PitchRole(id: 'home-rcb', label: 'Sağ stoper', shortLabel: 'SĞS', side: 'home', x: 0.62, y: 0.80),
  PitchRole(id: 'home-rb', label: 'Sağ bek', shortLabel: 'SĞ', side: 'home', x: 0.86, y: 0.80),
  PitchRole(id: 'home-lw', label: 'Sol kanat', shortLabel: 'SK', side: 'home', x: 0.14, y: 0.68),
  PitchRole(id: 'home-lcm', label: 'Sol orta', shortLabel: 'SO', side: 'home', x: 0.38, y: 0.68),
  PitchRole(id: 'home-rcm', label: 'Sağ orta', shortLabel: 'SĞO', side: 'home', x: 0.62, y: 0.68),
  PitchRole(id: 'home-rw', label: 'Sağ kanat', shortLabel: 'SĞK', side: 'home', x: 0.86, y: 0.68),
  PitchRole(id: 'home-lf', label: 'Sol forvet', shortLabel: 'SF', side: 'home', x: 0.36, y: 0.56),
  PitchRole(id: 'home-rf', label: 'Sağ forvet', shortLabel: 'SĞF', side: 'home', x: 0.64, y: 0.56),
];

double pitchDistance(double x, double y, double otherX, double otherY) {
  final dx = x - otherX;
  final dy = y - otherY;
  return math.sqrt(dx * dx + dy * dy);
}

bool isPlaced(LineupSlot slot) =>
    slot.x >= 0 && slot.x <= 1 && slot.y >= 0 && slot.y <= 1;

Map<String, LineupSlot> playersByRole(
  List<PitchRole> roles,
  List<LineupSlot> slots,
) {
  final pairs = <({LineupSlot slot, PitchRole role, double distance})>[];
  for (final slot in slots) {
    if (!isPlaced(slot)) continue;
    for (final role in roles) {
      final distance = pitchDistance(slot.x, slot.y, role.x, role.y);
      if (distance <= snapDistance) {
        pairs.add((slot: slot, role: role, distance: distance));
      }
    }
  }
  pairs.sort((a, b) => a.distance.compareTo(b.distance));
  final usedSlots = <String>{};
  final usedRoles = <String>{};
  final result = <String, LineupSlot>{};
  for (final pair in pairs) {
    if (usedSlots.contains(pair.slot.userId) || usedRoles.contains(pair.role.id)) {
      continue;
    }
    usedSlots.add(pair.slot.userId);
    usedRoles.add(pair.role.id);
    result[pair.role.id] = pair.slot;
  }
  return result;
}

List<LineupSlot> placeOnRole({
  required List<LineupSlot> slots,
  required List<PitchRole> roles,
  required String userId,
  required PitchRole role,
}) {
  final next = [...slots];
  final moverIndex = next.indexWhere((slot) => slot.userId == userId);
  if (moverIndex < 0) return slots;

  final taken = playersByRole(roles, next);
  final occupant = taken[role.id];
  if (occupant != null && occupant.userId != userId) {
    final occupantIndex = next.indexWhere((slot) => slot.userId == occupant.userId);
    final moverRoleId = taken.entries
        .where((entry) => entry.value.userId == userId)
        .map((entry) => entry.key)
        .firstOrNull;
    final moverRole = roles.where((item) => item.id == moverRoleId).firstOrNull;
    if (occupantIndex >= 0) {
      next[occupantIndex] = moverRole == null
          ? next[occupantIndex].copyWith(x: -1, y: -1)
          : next[occupantIndex].copyWith(
              x: moverRole.x,
              y: moverRole.y,
              side: moverRole.side,
            );
    }
  }

  next[moverIndex] = next[moverIndex].copyWith(
    x: role.x,
    y: role.y,
    side: role.side,
  );
  return next;
}

List<LineupSlot> clearPlacement({
  required List<LineupSlot> slots,
  required String userId,
}) {
  final next = [...slots];
  final index = next.indexWhere((slot) => slot.userId == userId);
  if (index < 0) return slots;
  next[index] = next[index].copyWith(x: -1, y: -1);
  return next;
}

List<LineupLine> lineupLines(String format, List<LineupSlot> slots) {
  final roles = pitchTemplate(format);
  final taken = playersByRole(roles, slots);
  return [
    for (final role in roles)
      LineupLine(
        side: role.side == 'home' ? 'Ev sahibi' : 'Rakip',
        role: role.label,
        player: taken[role.id]?.label ?? 'Boş',
      ),
  ];
}

String sideLabel(String side) => side == 'home' ? 'Ev sahibi' : 'Rakip';
