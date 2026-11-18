import 'package:flutter/material.dart';

/// Displays the top AI visual breed matches for an analyzed pet photo and
/// optionally lets the user tap a match to apply that breed.
class AiVisualMatchesCard extends StatelessWidget {
  final List<Map<String, dynamic>> matches;
  final String? selectedBreedName;
  final ValueChanged<Map<String, dynamic>>? onSelectMatch;

  const AiVisualMatchesCard({
    super.key,
    required this.matches,
    this.selectedBreedName,
    this.onSelectMatch,
  });

  @override
  Widget build(BuildContext context) {
    final visible = matches.take(3).toList();
    if (visible.isEmpty) {
      return const SizedBox.shrink();
    }

    final normalizedSelected = (selectedBreedName ?? '').trim().toLowerCase();
    final sparkleColor = Colors.amber.shade800;
    final headingColor = Colors.brown.shade700;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_awesome, size: 13, color: sparkleColor),
              const SizedBox(width: 4),
              Text(
                'Top visual matches',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: headingColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: visible.map((match) {
              final label = (match['label'] ?? '').toString().trim();
              final score = (match['score'] as num?)?.toDouble() ?? 0.0;
              final pct = (score * 100).clamp(0.0, 100.0).toStringAsFixed(1);
              final isSelected = normalizedSelected.isNotEmpty &&
                  label.toLowerCase() == normalizedSelected;

              return ActionChip(
                label: Text(
                  '$label ($pct%)',
                  style: TextStyle(
                    fontSize: isSelected ? 13.0 : 11.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? headingColor : Colors.brown.shade800,
                  ),
                ),
                backgroundColor: isSelected
                    ? headingColor.withValues(alpha: 0.10)
                    : const Color(0xFFFFF7F0),
                side: BorderSide(
                  color: isSelected ? headingColor : Colors.brown.shade200,
                  width: isSelected ? 2.0 : 1.0,
                ),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                onPressed:
                    onSelectMatch == null ? null : () => onSelectMatch!(match),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
