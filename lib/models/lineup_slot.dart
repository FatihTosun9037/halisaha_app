class LineupSlot {
  const LineupSlot({
    required this.userId,
    required this.label,
    required this.side,
    required this.x,
    required this.y,
  });

  final String userId;
  final String label;
  final String side;
  final double x;
  final double y;

  LineupSlot copyWith({String? label, String? side, double? x, double? y}) {
    return LineupSlot(
      userId: userId,
      label: label ?? this.label,
      side: side ?? this.side,
      x: x ?? this.x,
      y: y ?? this.y,
    );
  }

  factory LineupSlot.fromJson(Map<String, dynamic> json) {
    return LineupSlot(
      userId: json['user_id'] as String,
      label: '',
      side: json['side'] as String? ?? 'home',
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
    );
  }
}

/// Katılımcı kimlikleri ile kişi listesini tek kadroda birleştirir.
/// İsim, dolu olan kayıttan gelir.
List<({String id, String label})> mergeRoster({
  required List<({String id, String label})> members,
  required List<({String id, String label})> contacts,
}) {
  final byId = <String, ({String id, String label})>{};
  for (final player in [...members, ...contacts]) {
    final name = player.label.trim();
    final current = byId[player.id];
    if (current == null ||
        (current.label == 'Oyuncu' && name.isNotEmpty && name != 'Oyuncu')) {
      byId[player.id] = (id: player.id, label: name.isEmpty ? 'Oyuncu' : name);
    }
  }
  return byId.values.toList();
}

List<LineupSlot> mergeLineup({
  required List<({String id, String label})> players,
  required List<LineupSlot> saved,
}) {
  final byId = {for (final slot in saved) slot.userId: slot};
  final slots = <LineupSlot>[];
  for (var i = 0; i < players.length; i++) {
    final player = players[i];
    final existing = byId[player.id];
    if (existing != null) {
      slots.add(existing.copyWith(label: player.label));
    } else {
      slots.add(
        LineupSlot(
          userId: player.id,
          label: player.label,
          side: 'home',
          x: -1,
          y: -1,
        ),
      );
    }
  }
  return slots;
}
