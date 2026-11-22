import 'package:flutter/material.dart';

class PetCareFields extends StatelessWidget {
  final Map<String, dynamic> value;
  final ValueChanged<Map<String, dynamic>> onChanged;
  const PetCareFields(
      {super.key, required this.value, required this.onChanged});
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
                    'Help Our AI Find the Best Forever Home',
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
              "Sharing honest, accurate details about this pet's behavior and care needs powers our compatibility engine—matching them with adopters whose lifestyle truly fits and preventing stressful returns. Leave any field as 'Unknown' if you're unsure.",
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
  Widget build(BuildContext context) => ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text(
          'Care & lifestyle details',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Color(0xFF5D1F00),
          ),
        ),
        subtitle: _buildAiCalloutBanner(),
        children: [
          for (final entry in options.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: DropdownButtonFormField<String>(
                initialValue: value[entry.key] as String? ?? 'unknown',
                isExpanded: true,
                decoration: _dropdownDecoration(labels[entry.key] ?? ''),
                items: ['unknown', ...entry.value]
                    .map((v) => DropdownMenuItem(
                        value: v, child: Text(v.replaceAll('_', ' '))))
                    .toList(),
                onChanged: (v) => onChanged({...value, entry.key: v}),
              ),
            ),
          for (final key in ['exercise_minutes', 'max_hours_alone'])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: DropdownButtonFormField<int>(
                initialValue: value[key] as int? ?? -1,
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
                      if (value[key] != null) value[key] as int
                    }.toList()
                      ..sort())
                  else
                    ...List.generate(25, (i) => i)
                ]
                    .map((v) => DropdownMenuItem(
                        value: v, child: Text(v == -1 ? 'Unknown' : '$v')))
                    .toList(),
                onChanged: (v) =>
                    onChanged({...value, key: v == -1 ? null : v}),
              ),
            ),
        ],
      );
}
