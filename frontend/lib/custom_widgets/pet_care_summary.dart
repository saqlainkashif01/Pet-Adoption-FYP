import 'package:flutter/material.dart';
import '../models/response_models/pet_response.dart';
import '../services/pet_discovery_service.dart';
import '../services/dialog_service.dart';
import '../helpers/locator.dart';
import 'pet_care_fields.dart';

class PetCareSummary extends StatefulWidget {
  final PetResponse pet;
  final bool canEdit;
  const PetCareSummary({super.key, required this.pet, required this.canEdit});
  @override
  State<PetCareSummary> createState() => _PetCareSummaryState();
}

class _PetCareSummaryState extends State<PetCareSummary> {
  bool saving = false;
  Future<void> edit() async {
    var draft = Map<String, dynamic>.from(widget.pet.careProfile);
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
                  title: const Text('Edit care details'),
                  content: SizedBox(
                      width: 500,
                      child: SingleChildScrollView(
                          child: PetCareFields(
                              value: draft,
                              onChanged: (v) =>
                                  setDialogState(() => draft = v)))),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Save'))
                  ],
                )));
    if (confirmed != true || !mounted) return;
    setState(() => saving = true);
    try {
      await PetDiscoveryService.saveCare(widget.pet.petId!, draft);
      if (mounted) setState(() => widget.pet.careProfile = draft);
      if (mounted) {
        locator<IDialogService>().showCustomPetDialog(
            'Care details saved. Updated donor listings require admin review.');
      }
    } catch (e) {
      if (mounted) {
        locator<IDialogService>().showCustomPetDialog(e.toString());
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final care = widget.pet.careProfile;
    final recognition = widget.pet.recognition;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 12),
      if (care.isEmpty)
        const Text('The donor has not supplied care details yet.'),
      for (final entry
          in care.entries.where((e) => e.value != null && e.value != 'unknown'))
        Text(
            '${PetCareFields.labels[entry.key] ?? entry.key.replaceAll('_', ' ')}: ${entry.value.toString().replaceAll('_', ' ')}'),
      const Text(
          'Donor-reported information; discuss individual needs before adoption.'),
      if (widget.canEdit)
        TextButton.icon(
            onPressed: saving ? null : edit,
            icon: const Icon(Icons.edit),
            label: Text(saving ? 'Saving…' : 'Edit care details')),
      if (recognition.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Text('Photo analysis',
            style: TextStyle(fontWeight: FontWeight.bold)),
        Text(recognition['status'] == 'suggested'
            ? 'AI breed suggestions — unverified'
            : 'AI analysis was uncertain'),
        for (final candidate in (recognition['candidates'] as List? ?? []))
          Text(
              '${candidate['label']} · model score ${((candidate['score'] as num) * 100).toStringAsFixed(1)}%'),
        Text('Donor-stated breed: ${widget.pet.breed ?? 'Unknown'}'),
        const Text('Photo analysis does not confirm ancestry or mixed breeds.'),
      ],
    ]);
  }
}
