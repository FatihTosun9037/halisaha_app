import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/models/lineup_slot.dart';
import 'package:halisaha_app/models/pitch_template.dart';

void main() {
  test('kadro şablonu iki takımın pozisyonunu sayar', () {
    expect(pitchTemplate('5v5'), hasLength(10));
    expect(pitchTemplate('7v7'), hasLength(14));
    expect(pitchTemplate('11v11'), hasLength(22));
    expect(
      pitchTemplate('7v7').where((role) => role.side == 'home'),
      hasLength(7),
    );
  });

  test('oyuncu belirtece bırakılınca yer ve yazı oluşur', () {
    const slots = [
      LineupSlot(userId: 'ali', label: 'Ali', side: 'home', x: -1, y: -1),
      LineupSlot(userId: 'berk', label: 'Berk', side: 'home', x: -1, y: -1),
    ];
    final roles = pitchTemplate('7v7');
    final keeper = roles.firstWhere((role) => role.id == 'home-gk');
    final placed = placeOnRole(
      slots: slots,
      roles: roles,
      userId: 'ali',
      role: keeper,
    );

    expect(placed.first.x, keeper.x);
    expect(placed.first.side, 'home');
    final lines = lineupLines('7v7', placed);
    expect(
      lines.firstWhere((line) => line.side == 'Ev sahibi' && line.role == 'Kaleci').player,
      'Ali',
    );
    expect(
      lines.firstWhere((line) => line.side == 'Rakip' && line.role == 'Kaleci').player,
      'Boş',
    );

    final swapped = placeOnRole(
      slots: placed,
      roles: roles,
      userId: 'berk',
      role: keeper,
    );
    expect(swapped.last.x, keeper.x);
    expect(swapped.first.x, -1);
  });
}
