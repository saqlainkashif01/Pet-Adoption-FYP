import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:petadoption/helpers/colors.dart';
import 'package:petadoption/helpers/pet_age_formatter.dart';

class PetAgeInputField extends StatelessWidget {
  final TextEditingController controller;
  final PetAgeUnit selectedUnit;
  final ValueChanged<PetAgeUnit> onUnitChanged;
  final bool enabled;
  final String? labelText;
  final BorderRadius? borderRadius;

  const PetAgeInputField({
    super.key,
    required this.controller,
    required this.selectedUnit,
    required this.onUnitChanged,
    this.enabled = true,
    this.labelText,
    this.borderRadius,
  });

  String _hintForUnit(PetAgeUnit unit) {
    switch (unit) {
      case PetAgeUnit.months:
        return 'e.g., 5 or 5 months';
      case PetAgeUnit.years:
        return 'e.g., 2, 0.5, or 2 years';
      case PetAgeUnit.yearsAndMonths:
        return 'e.g., 1 yr 6 mos';
    }
  }

  void _handleChipTap(PetAgeUnit unit) {
    if (!enabled) return;
    onUnitChanged(unit);
    final raw = controller.text.trim();
    if (raw.isEmpty) return;

    if (unit == PetAgeUnit.yearsAndMonths && raw.contains('.')) {
      final parsed = PetAgeFormatter.parse(raw, defaultUnit: selectedUnit);
      if (parsed != null) {
        controller.text = parsed.display;
        controller.selection = TextSelection.collapsed(
          offset: controller.text.length,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DefaultTextInput(
          controller: controller,
          labelText: labelText,
          hintText: _hintForUnit(selectedUnit),
          enabled: enabled,
          keyboardType: TextInputType.text,
          icon: Icons.cake_outlined,
          borderRadius: borderRadius,
          validator: (value) => PetAgeFormatter.validate(
            value,
            defaultUnit: selectedUnit,
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _buildUnitChip(
                label: 'Months',
                unit: PetAgeUnit.months,
              ),
              _buildUnitChip(
                label: 'Years',
                unit: PetAgeUnit.years,
              ),
              _buildUnitChip(
                label: 'Years & Months',
                unit: PetAgeUnit.yearsAndMonths,
              ),
            ],
          ),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            final text = value.text.trim();
            if (text.isEmpty) {
              return Padding(
                padding: const EdgeInsets.only(left: 8, top: 6),
                child: Text(
                  'e.g., 5 months, 0.5, 2 years, or 1 yr 6 mos',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              );
            }
            final parsed = PetAgeFormatter.parse(
              text,
              defaultUnit: selectedUnit,
            );
            if (parsed == null) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(left: 8, top: 6),
              child: Text(
                'Display: ${parsed.display}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: Colors.brown.shade700,
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildUnitChip({
    required String label,
    required PetAgeUnit unit,
  }) {
    final isSelected = selectedUnit == unit;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          color: isSelected ? Colors.white : darkbrown,
        ),
      ),
      selected: isSelected,
      onSelected: enabled ? (_) => _handleChipTap(unit) : null,
      selectedColor: darkbrown,
      backgroundColor: Colors.white,
      side: BorderSide(
        color: isSelected ? darkbrown : Colors.brown.shade200,
      ),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}
