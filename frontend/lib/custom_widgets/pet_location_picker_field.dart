import 'package:flutter/material.dart';
import 'package:petadoption/views/widgets/listing_location_map_picker.dart';

class PetLocationPickerField extends StatelessWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final String? initialLabel;
  final void Function(double latitude, double longitude, String locationLabel)
      onLocationChanged;

  const PetLocationPickerField({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.initialLabel,
    required this.onLocationChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListingLocationMapPicker(
      initialLatitude: initialLatitude,
      initialLongitude: initialLongitude,
      initialLabel: initialLabel,
      onLocationChanged: onLocationChanged,
    );
  }
}
