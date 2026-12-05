import 'package:flutter/material.dart';
import 'app_network_image.dart';
import 'mode_switch_prompt.dart';
import 'pet_match_loader.dart';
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

  static const Color espresso = Color(0xFF3D1C06);
  static const Color deepBrown = Color(0xFF522501);
  static const Color warmAmber = Color(0xFFF7992C);
  static const Color darkAmber = Color(0xFFE65100);
  static const Color creamBg = Color(0xFFFFF8F2);
  static const Color cardBorder = Color(0xFFEADBCE);

  @override
  void initState() {
    super.initState();
    load();
    locator<GlobalService>().activeRoleNotifier.addListener(_onRoleChanged);
    locator<GlobalService>().favouriteViewmodel.addListener(_onFavoritesChanged);
  }

  void _onRoleChanged() {
    if (mounted) load();
  }

  void _onFavoritesChanged() {
    // When a pet is favorited or unfavorited, cleanly refresh recommendations
    // so behavioral re-ranking is immediately reflected
    if (mounted) load();
  }

  @override
  void dispose() {
    locator<GlobalService>().activeRoleNotifier.removeListener(_onRoleChanged);
    locator<GlobalService>().favouriteViewmodel.removeListener(_onFavoritesChanged);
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
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;
    return Padding(
      padding: EdgeInsets.symmetric(
          horizontal: 16, vertical: isMobile ? 8 : 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: warmAmber.withOpacity(0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.auto_awesome_rounded,
                color: deepBrown, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recommended for Your Lifestyle',
                  style: TextStyle(
                    fontSize: isMobile ? 17 : 19,
                    fontWeight: FontWeight.bold,
                    color: espresso,
                  ),
                ),
                const Text(
                  'Weighted Cosine Match + Behavioral Affinity Re-Ranking',
                  style: TextStyle(
                    fontSize: 11,
                    color: Color(0xFF8D6E63),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: busy ? null : load,
            tooltip: 'Refresh suggestions',
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            padding: const EdgeInsets.all(6),
            icon: const Icon(Icons.refresh_rounded, color: deepBrown),
          ),
        ]),
        const SizedBox(height: 4),
        Text(
          'Personalized using your questionnaire responses, donor care profiles, and favorited pet affinities.',
          style: TextStyle(
              fontSize: 12, color: Colors.grey.shade700, height: 1.3),
        ),
        const SizedBox(height: 2),
        TextButton.icon(
          onPressed: busy ? null : edit,
          style: TextButton.styleFrom(
            foregroundColor: deepBrown,
            padding: const EdgeInsets.symmetric(vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            alignment: Alignment.centerLeft,
          ),
          icon: const Icon(Icons.tune_rounded, size: 17),
          label: Text(
            requiredQuestionnaire
                ? 'Complete your questionnaire'
                : 'Edit lifestyle preferences',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
        ),
        const SizedBox(height: 4),
          if (busy)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: PetMatchLoader(
                message: 'Curating personalized hybrid recommendations...',
                size: 32,
              ),
            )
          else if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(error!, style: const TextStyle(color: Colors.red)),
            )
          else if (requiredQuestionnaire)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: creamBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Answer a few lifestyle questions to see suggestions.',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: deepBrown,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Complete your questionnaire to unlock personalized weighted cosine matching and compatibility breakdown.',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: deepBrown,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: edit,
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: const Text('Start Questionnaire'),
                  ),
                ],
              ),
            )
          else if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No available pets match your selected species and household requirements yet. You can edit preferences or browse all pets below.',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              ),
            )
          else
            for (final raw in items.take(6)) _item(raw as Map<String, dynamic>),
        ]),
      );
  }

  Widget _item(Map<String, dynamic> row) {
    final pet = PetResponse.fromJson(row['pet'] as Map<String, dynamic>);
    final match = (row['match'] as Map<String, dynamic>?) ?? {};
    final int score = (match['match_score'] ?? match['score'] ?? 0) as int;
    final int coverage = (match['coverage'] ?? 0) as int;
    final reasons =
        ((match['match_reasons'] ?? match['reasons']) as List? ?? []).cast<String>();
    final cautions =
        ((match['caution_notes'] ?? match['cautions']) as List? ?? []).cast<String>();

    final favVm = locator<GlobalService>().favouriteViewmodel;
    final bool isFav = pet.petId != null && favVm.isFavourite(pet.petId!);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cardBorder, width: 1.1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C3D1C06),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          childrenPadding:
              const EdgeInsets.only(left: 14, right: 14, bottom: 14),
          leading: Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: pet.image != null && pet.image!.isNotEmpty
                      ? AppNetworkImage(
                          imageUrl: pet.image!,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => const Center(
                            child: Icon(Icons.pets, color: deepBrown, size: 28),
                          ),
                        )
                      : Container(
                          color: creamBg,
                          child: const Icon(Icons.pets,
                              color: deepBrown, size: 28),
                        ),
                ),
              ),
            ],
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  pet.name ?? 'Pet',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: espresso,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              // Match Score Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: score >= 75
                        ? [const Color(0xFF2E7D32), const Color(0xFF43A047)]
                        : score >= 50
                            ? [warmAmber, darkAmber]
                            : [const Color(0xFFC62828), const Color(0xFFD32F2F)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$score% Match',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (pet.isShelterListing == true) ...[
                const SizedBox(height: 2),
                VerifiedShelterBadge(
                  shelterName: pet.shelterName,
                  compact: true,
                ),
              ],
              const SizedBox(height: 2),
              Text(
                '${pet.breed ?? pet.animal ?? ''}${pet.location != null && pet.location!.isNotEmpty ? ' · ${pet.location}' : ''}',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              // 1-2 Compact XAI Reason Pills directly on the card
              if (reasons.isNotEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: reasons.take(2).map((reason) {
                    final bool isBoosted =
                        reason.toLowerCase().contains('favorite') ||
                            reason.toLowerCase().contains('boost');
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: isBoosted
                            ? const Color(0xFFFFF3E0)
                            : const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isBoosted
                              ? const Color(0xFFFFCC80)
                              : const Color(0xFFA5D6A7),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isBoosted
                                ? Icons.favorite_rounded
                                : Icons.check_circle_rounded,
                            size: 11,
                            color: isBoosted
                                ? const Color(0xFFE65100)
                                : const Color(0xFF2E7D32),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            reason,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: isBoosted
                                  ? const Color(0xFFBF360C)
                                  : const Color(0xFF1B5E20),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
          children: [
            const Divider(color: cardBorder, height: 1),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Profile coverage: $coverage%',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                // Favorite heart button
                IconButton(
                  iconSize: 22,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: Icon(
                    isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: isFav ? Colors.red : Colors.grey.shade400,
                  ),
                  tooltip: isFav ? 'Remove from favorites' : 'Add to favorites',
                  onPressed: pet.petId == null
                      ? null
                      : () async {
                          if (isFav) {
                            await favVm.deleteFavourites(pet.petId!);
                          } else {
                            await favVm.addFavourites(pet.petId!);
                          }
                        },
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (reasons.isEmpty)
              const Text('Not enough matching care details reported yet.',
                  style: TextStyle(fontSize: 12))
            else
              ...reasons.map(
                (reason) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    children: [
                      const Icon(Icons.check_rounded,
                          size: 14, color: Color(0xFF2E7D32)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          reason,
                          style: const TextStyle(
                            fontSize: 12,
                            color: espresso,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            for (final caution in cautions)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded,
                        size: 14, color: darkAmber),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        caution,
                        style: const TextStyle(
                          fontSize: 12,
                          color: darkAmber,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PetPhotoDownloadButton(pet: pet),
                const SizedBox(width: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: deepBrown,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                  ),
                  onPressed: () => widget.onOpenPet(pet),
                  icon: const Icon(Icons.arrow_forward_rounded, size: 15),
                  label: const Text('View Pet & AI Breakdown',
                      style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
