import 'package:material_ui/material_ui.dart';

import '../models/player_position.dart';

class PlayerPositionField extends StatelessWidget {
  const PlayerPositionField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Mevki',
    this.emptyLabel,
  });

  final String? value;
  final ValueChanged<String?> onChanged;
  final String label;
  final String? emptyLabel;

  @override
  Widget build(BuildContext context) {
    final allowsEmpty = emptyLabel != null;
    final selected = isPlayerPosition(value)
        ? value
        : allowsEmpty
        ? ''
        : null;

    return DropdownButtonFormField<String>(
      initialValue: selected,
      decoration: InputDecoration(labelText: label),
      hint: const Text('Mevki seç'),
      items: [
        if (allowsEmpty)
          DropdownMenuItem(value: '', child: Text(emptyLabel!)),
        for (final position in playerPositions)
          DropdownMenuItem(value: position, child: Text(position)),
      ],
      onChanged: (choice) => onChanged(choice == null || choice.isEmpty ? null : choice),
    );
  }
}
