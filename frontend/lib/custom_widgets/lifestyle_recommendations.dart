import 'package:flutter/material.dart';
import 'pet_photo_download_button.dart';
import '../helpers/locator.dart';
import '../models/response_models/pet_response.dart';
import '../services/global_service.dart';
import '../services/pet_discovery_service.dart';
import '../viewModel/home_view_model.dart';
import '../views/questionnaire/questionnaire_screen.dart';

class LifestyleRecommendations extends StatefulWidget {
  final ValueChanged<PetResponse> onOpenPet;
  const LifestyleRecommendations({super.key, required this.onOpenPet});
  @override
  State<LifestyleRecommendations> createState() =>
      _LifestyleRecommendationsState();
}

class _LifestyleRecommendationsState extends State<LifestyleRecommendations> {
  bool busy = true, requiredQuestionnaire = false;
  String? error;
  List<dynamic> items = [];
  @override
  void initState() {
    super.initState();
    load();
    locator<GlobalService>().activeRoleNotifier.addListener(_onRoleChanged);
  }

  void _onRoleChanged() {
    if (mounted) load();
  }

  @override
  void dispose() {
    locator<GlobalService>().activeRoleNotifier.removeListener(_onRoleChanged);
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = await PetDiscoveryService.recommendations();
      if (mounted) {
        final currentUserId = locator<GlobalService>().getuser()?.userId;
        final rawItems = (data['items'] as List? ?? []);
        final filteredItems = currentUserId == null
            ? rawItems
            : rawItems.where((row) {
                if (row is Map && row['pet'] is Map) {
                  final petMap = row['pet'] as Map;
                  final donorId =
                      (petMap['donor_id'] ?? petMap['user_id'])?.toString();
                  return donorId != currentUserId;
                }
                return true;
              }).toList();
        setState(() {
          requiredQuestionnaire = data['questionnaire_required'] == true;
          items = filteredItems;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit() async {
    await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const QuestionnaireScreen()));
    if (mounted) {
      await load();
    }
    if (locator.isRegistered<HomeViewModel>()) {
      await locator<HomeViewModel>().getPets();
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(
                child: Text('Recommended for your lifestyle',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
            IconButton(
                onPressed: busy ? null : load,
                tooltip: 'Refresh suggestions',
                icon: const Icon(Icons.refresh)),
          ]),
          const Text(
              'Based on your answers and donor-reported care needs. Scores describe matching criteria, not adoption success or personality.'),
          TextButton.icon(
              onPressed: busy ? null : edit,
              icon: const Icon(Icons.tune),
              label: Text(requiredQuestionnaire
                  ? 'Complete your questionnaire'
                  : 'Edit lifestyle preferences')),
          if (busy)
            const LinearProgressIndicator()
          else if (error != null)
            Text(error!)
          else if (requiredQuestionnaire)
            const Text(
                'Answer a few questions to see suggestions. Complete these before requesting adoption or a meetup.')
          else if (items.isEmpty)
            const Text(
                'No available pets match your selected species and household requirements yet. You can edit preferences or browse all pets below.')
          else
            for (final raw in items.take(6)) _item(raw as Map<String, dynamic>),
        ]),
      );
  Widget _item(Map<String, dynamic> row) {
    final pet = PetResponse.fromJson(row['pet'] as Map<String, dynamic>);
    final match = row['match'] as Map<String, dynamic>;
    final reasons = (match['reasons'] as List).cast<String>();
    final cautions = (match['cautions'] as List).cast<String>();
    return Card(
        child: ExpansionTile(
      leading: CircleAvatar(
          backgroundImage: pet.image == null || pet.image!.isEmpty
              ? null
              : NetworkImage(pet.image!),
          child: pet.image == null || pet.image!.isEmpty
              ? const Icon(Icons.pets)
              : null),
      title: Text('${pet.name ?? 'Pet'} · ${match['score']}/100 match'),
      subtitle: Text(
          '${pet.breed ?? pet.animal ?? ''}\nCare information coverage: ${match['coverage']}%'),
      childrenPadding: const EdgeInsets.all(12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (reasons.isEmpty)
          const Text('Not enough matching care details yet.'),
        for (final reason in reasons) Text('✓ $reason'),
        for (final caution in cautions)
          Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(caution,
                  style: const TextStyle(color: Colors.deepOrange))),
        TextButton(
            onPressed: () => widget.onOpenPet(pet),
            child: const Text('View pet')),
        PetPhotoDownloadButton(pet: pet),
      ],
    ));
  }
}
