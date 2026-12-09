import 'package:flutter/material.dart';

class PetCareFields extends StatelessWidget {
  final Map<String, dynamic> value;
  final ValueChanged<Map<String, dynamic>> onChanged;
  final String title;
  final String? helperSubtitle;
  final bool initiallyExpanded;

  const PetCareFields({
    super.key,
    required this.value,
    required this.onChanged,
    this.title = 'Care & lifestyle details',
    this.helperSubtitle,
    this.initiallyExpanded = false,
  });

  static const options = {
    'size': ['small', 'medium', 'large'],
    'energy': ['calm', 'playful', 'high_energy'],
    'grooming': ['low', 'moderate', 'high'],
    'noise': ['low', 'medium', 'high'],
    'care_budget': ['low', 'medium', 'high'],
    'experience': ['first_time', 'some', 'experienced'],
    'children': ['yes', 'no'],
    'cats': ['yes', 'no'],
    'dogs': ['yes', 'no'],
    'apartment': ['yes', 'no'],
  };
  static const labels = {
    'size': 'Adult size',
    'energy': 'Energy level',
    'grooming': 'Grooming needs',
    'noise': 'Noise level',
    'care_budget': 'Monthly care cost level',
    'experience': 'Owner experience needed',
    'children': 'Comfortable with children',
    'cats': 'Comfortable with cats',
    'dogs': 'Comfortable with dogs',
    'apartment': 'Suitable for apartment living',
  };

  /// Normalizes all 12 Care & Lifestyle fields so dropdowns pre-populate cleanly.
  static Map<String, dynamic> normalizeCareProfile(Map<String, dynamic>? raw) {
    final source = raw ?? const <String, dynamic>{};
    final normalized = <String, dynamic>{};

    for (final entry in options.entries) {
      final rawVal = source[entry.key]?.toString().trim().toLowerCase() ?? '';
      normalized[entry.key] =
          entry.value.contains(rawVal) ? rawVal : 'unknown';
    }

    for (final numKey in ['exercise_minutes', 'max_hours_alone']) {
      final rawVal = source[numKey];
      int? parsed;
      if (rawVal is int) {
        parsed = rawVal;
      } else if (rawVal is num) {
        parsed = rawVal.toInt();
      } else if (rawVal != null) {
        parsed = int.tryParse(rawVal.toString().trim());
      }
      if (parsed == null || parsed < 0) {
        normalized[numKey] = null;
      } else if (numKey == 'max_hours_alone' && parsed > 24) {
        normalized[numKey] = 24;
      } else if (numKey == 'exercise_minutes' && parsed > 600) {
        normalized[numKey] = 600;
      } else {
        normalized[numKey] = parsed;
      }
    }

    return normalized;
  }

  /// Counts how many of the 12 Care & Lifestyle fields are still `'unknown'` / unset.
  static int countMissingCareFields(Map<String, dynamic>? raw) {
    final normalized = normalizeCareProfile(raw);
    int missing = 0;
    for (final key in options.keys) {
      final val = normalized[key]?.toString().trim().toLowerCase();
      if (val == null || val.isEmpty || val == 'unknown') {
        missing++;
      }
    }
    for (final numKey in ['exercise_minutes', 'max_hours_alone']) {
      final val = normalized[numKey];
      if (val == null || (val is int && val < 0)) {
        missing++;
      }
    }
    return missing;
  }

  InputDecoration _dropdownDecoration(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: Colors.grey),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: Colors.grey),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: const BorderSide(color: Color(0xFF5D1F00), width: 1.5),
        ),
      );

  Widget _buildAiCalloutBanner() => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8, bottom: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF8EE),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFFE0B2), width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: Colors.amber.shade900,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Match With the Right Home',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF5D1F00),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              helperSubtitle ??
                  "Share accurate behavior and care details to match this pet with a compatible lifestyle. Leave any field as 'Unknown' if unsure.",
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                color: Colors.brown.shade800,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final normalized = normalizeCareProfile(value);
    return ExpansionTile(
      initiallyExpanded: initiallyExpanded,
      tilePadding: EdgeInsets.zero,
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: Color(0xFF3D1B00),
        ),
      ),
      subtitle: _buildAiCalloutBanner(),
      children: [
        for (final entry in options.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: DropdownButtonFormField<String>(
              initialValue: normalized[entry.key] as String? ?? 'unknown',
              isExpanded: true,
              decoration: _dropdownDecoration(labels[entry.key] ?? ''),
              items: ['unknown', ...entry.value]
                  .map((v) => DropdownMenuItem(
                      value: v, child: Text(v.replaceAll('_', ' '))))
                  .toList(),
              onChanged: (v) => onChanged({...normalized, entry.key: v}),
            ),
          ),
        for (final key in ['exercise_minutes', 'max_hours_alone'])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: DropdownButtonFormField<int>(
              initialValue: normalized[key] as int? ?? -1,
              isExpanded: true,
              decoration: _dropdownDecoration(key == 'exercise_minutes'
                  ? 'Daily exercise needed (minutes)'
                  : 'Maximum hours comfortably alone'),
              items: [
                -1,
                if (key == 'exercise_minutes')
                  ...({
                    0,
                    15,
                    30,
                    45,
                    60,
                    90,
                    120,
                    180,
                    240,
                    if (normalized[key] != null) normalized[key] as int
                  }.toList()
                    ..sort())
                else
                  ...List.generate(25, (i) => i)
              ]
                  .map((v) => DropdownMenuItem(
                      value: v, child: Text(v == -1 ? 'Unknown' : '$v')))
                  .toList(),
              onChanged: (v) =>
                  onChanged({...normalized, key: v == -1 ? null : v}),
            ),
          ),
      ],
    );
  }
}
