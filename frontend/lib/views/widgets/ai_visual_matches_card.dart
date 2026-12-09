import 'package:flutter/material.dart';

/// Displays the top AI visual breed matches for an analyzed pet photo and
/// optionally lets the user tap a match to apply that breed.
class AiVisualMatchesCard extends StatelessWidget {
  final List<Map<String, dynamic>> matches;
  final String? selectedBreedName;
  final ValueChanged<Map<String, dynamic>>? onSelectMatch;
  final String? fallbackBreedChipLabel;
  final String? subtitleText;

  const AiVisualMatchesCard({
    super.key,
    required this.matches,
    this.selectedBreedName,
    this.onSelectMatch,
    this.fallbackBreedChipLabel,
    this.subtitleText,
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
    final fallbackLabel = fallbackBreedChipLabel?.trim();
    final showFallbackChip = fallbackLabel != null &&
        fallbackLabel.isNotEmpty &&
        !visible.any(
          (m) =>
              (m['label'] ?? '').toString().trim().toLowerCase() ==
              fallbackLabel.toLowerCase(),
        );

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
          if (subtitleText != null && subtitleText!.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subtitleText!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: Colors.brown.shade600,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              ...visible.map((match) {
                final label = (match['label'] ?? '').toString().trim();
                final rawScore = (match['score'] as num?)?.toDouble() ?? 0.0;
                final normalizedScore =
                    rawScore > 1.0 ? (rawScore / 100.0) : rawScore;
                final pct =
                    (normalizedScore * 100).clamp(0.0, 100.0).toStringAsFixed(1);
                return _buildBreedChip(
                  displayText: '$label ($pct%)',
                  isSelected: normalizedSelected.isNotEmpty &&
                      label.toLowerCase() == normalizedSelected,
                  headingColor: headingColor,
                  onPressed: onSelectMatch == null
                      ? null
                      : () => onSelectMatch!(match),
                );
              }),
              if (showFallbackChip)
                _buildBreedChip(
                  displayText: fallbackLabel,
                  isSelected: normalizedSelected.isNotEmpty &&
                      fallbackLabel.toLowerCase() == normalizedSelected,
                  headingColor: headingColor,
                  onPressed: onSelectMatch == null
                      ? null
                      : () => onSelectMatch!({'label': fallbackLabel}),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBreedChip({
    required String displayText,
    required bool isSelected,
    required Color headingColor,
    required VoidCallback? onPressed,
  }) {
    return ActionChip(
      label: Text(
        displayText,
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
      onPressed: onPressed,
    );
  }
}
