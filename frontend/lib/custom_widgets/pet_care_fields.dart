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
  @override
  Widget build(BuildContext context) => ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('Care & lifestyle details'),
        subtitle: const Text('Help adopters find a suitable companion'),
        children: [
          const Text(
              'Describe this individual pet. Choose Unknown when unsure; these details help matching and are not guarantees.'),
          for (final entry in options.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: DropdownButtonFormField<String>(
                initialValue: value[entry.key] as String? ?? 'unknown',
                isExpanded: true,
                decoration: InputDecoration(
                    labelText: labels[entry.key],
                    border: const OutlineInputBorder()),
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
                decoration: InputDecoration(
                    labelText: key == 'exercise_minutes'
                        ? 'Daily exercise needed (minutes)'
                        : 'Maximum hours comfortably alone',
                    border: const OutlineInputBorder()),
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
