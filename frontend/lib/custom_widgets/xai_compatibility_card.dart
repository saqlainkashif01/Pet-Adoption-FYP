import 'package:flutter/material.dart';
import '../models/response_models/pet_response.dart';
import '../views/questionnaire/questionnaire_screen.dart';
import 'pet_match_loader.dart';

class XaiCompatibilityCard extends StatelessWidget {
  final PetResponse pet;
  final Map<String, dynamic>? matchData;
  final bool isLoading;
  final bool questionnaireRequired;
  final VoidCallback? onRefresh;

  const XaiCompatibilityCard({
    super.key,
    required this.pet,
    required this.matchData,
    this.isLoading = false,
    this.questionnaireRequired = false,
    this.onRefresh,
  });

  static const Color espresso = Color(0xFF3D1C06);
  static const Color deepBrown = Color(0xFF522501);
  static const Color warmAmber = Color(0xFFF7992C);
  static const Color darkAmber = Color(0xFFE65100);
  static const Color creamBg = Color(0xFFFFF8F2);
  static const Color cardBorder = Color(0xFFEADBCE);

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: creamBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cardBorder),
        ),
        child: const PetMatchLoader(
          message: 'Computing Explainable AI Compatibility...',
          size: 32,
        ),
      );
    }

    if (questionnaireRequired) {
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: creamBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: warmAmber.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.psychology_alt_rounded,
                      color: deepBrown, size: 22),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Explainable AI Compatibility',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: deepBrown,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Complete your lifestyle questionnaire to view your personalized compatibility score, visual breakdown, and 6D vector comparison with ${pet.name ?? 'this pet'}.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700, height: 1.4),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: deepBrown,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const QuestionnaireScreen()),
                  );
                  if (onRefresh != null) onRefresh!();
                },
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: const Text('Complete Questionnaire'),
              ),
            ),
          ],
        ),
      );
    }

    if (matchData == null) {
      return const SizedBox.shrink();
    }

    final match = matchData!;
    final int matchScore =
        (match['match_score'] ?? match['score'] ?? 0) as int;
    final subScores =
        (match['sub_scores'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final reasons = ((match['match_reasons'] ?? match['reasons']) as List? ?? [])
        .cast<String>();
    final cautions =
        ((match['caution_notes'] ?? match['cautions']) as List? ?? [])
            .cast<String>();
    final vectorComparison =
        match['vector_comparison'] as Map<String, dynamic>?;

    final int spaceFit = (subScores['space_fit'] ?? 50) as int;
    final int lifestyleEnergy =
        (subScores['lifestyle_energy'] ?? 50) as int;
    final int careSchedule = (subScores['care_schedule'] ?? 50) as int;
    final int householdSafety =
        (subScores['household_safety'] ?? 50) as int;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: creamBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cardBorder, width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A3D1C06),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          childrenPadding:
              const EdgeInsets.only(left: 16, right: 16, bottom: 18),
          title: Row(
            children: [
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
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI Compatibility Breakdown',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: deepBrown,
                      ),
                    ),
                    Text(
                      'Weighted Cosine Similarity + Favorite Affinity',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF8D6E63),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: matchScore >= 75
                    ? [const Color(0xFF2E7D32), const Color(0xFF43A047)]
                    : matchScore >= 50
                        ? [warmAmber, darkAmber]
                        : [const Color(0xFFC62828), const Color(0xFFD32F2F)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 4,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              '$matchScore% Match',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
          children: [
            const Divider(color: cardBorder, height: 1),
            const SizedBox(height: 14),

            // 4 Visual Breakdown Bars
            _buildScoreBar(
              title: 'Living Space Fit',
              score: spaceFit,
              icon: Icons.home_rounded,
              color: const Color(0xFF3E8E41),
            ),
            const SizedBox(height: 10),
            _buildScoreBar(
              title: 'Energy & Lifestyle',
              score: lifestyleEnergy,
              icon: Icons.bolt_rounded,
              color: warmAmber,
            ),
            const SizedBox(height: 10),
            _buildScoreBar(
              title: 'Care & Schedule',
              score: careSchedule,
              icon: Icons.access_time_filled_rounded,
              color: const Color(0xFF0288D1),
            ),
            const SizedBox(height: 10),
            _buildScoreBar(
              title: 'Household Safety',
              score: householdSafety,
              icon: Icons.verified_user_rounded,
              color: householdSafety <= 30
                  ? const Color(0xFFD32F2F)
                  : const Color(0xFF6A1B9A),
            ),

            // Positive Match Badges
            if (reasons.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Compatibility Strengths',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: deepBrown,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: reasons.map((reason) {
                  final bool isBoosted = reason.toLowerCase().contains('favorite') ||
                      reason.toLowerCase().contains('boost');
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isBoosted
                          ? const Color(0xFFFFF3E0)
                          : const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isBoosted
                            ? const Color(0xFFFFB74D)
                            : const Color(0xFFA5D6A7),
                        width: 0.9,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isBoosted
                              ? Icons.favorite_rounded
                              : Icons.check_circle_rounded,
                          size: 14,
                          color: isBoosted
                              ? const Color(0xFFE65100)
                              : const Color(0xFF2E7D32),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          reason,
                          style: TextStyle(
                            fontSize: 12,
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

            // Care Considerations / Caution Notes (if any)
            if (cautions.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFFCC80), width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.warning_amber_rounded,
                            size: 18, color: Color(0xFFE65100)),
                        SizedBox(width: 6),
                        Text(
                          'Care Considerations',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFBF360C),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...cautions.map(
                      (note) => Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('• ',
                                style: TextStyle(
                                    color: Color(0xFFBF360C),
                                    fontWeight: FontWeight.bold)),
                            Expanded(
                              child: Text(
                                note,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF5D4037),
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // "View Vector Comparison" Action Button
            if (vectorComparison != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: deepBrown,
                    side: const BorderSide(color: Color(0xFF8D6E63), width: 1.2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onPressed: () => _showVectorComparisonModal(
                      context, vectorComparison, pet.name ?? 'Pet'),
                  icon: const Icon(Icons.compare_arrows_rounded, size: 20),
                  label: const Text(
                    'View Vector Comparison',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildScoreBar({
    required String title,
    required int score,
    required IconData icon,
    required Color color,
  }) {
    final double fraction = (score.clamp(0, 100)) / 100.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: espresso,
                ),
              ),
            ),
            Text(
              '$score%',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 7,
            backgroundColor: Colors.black.withOpacity(0.06),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  void _showVectorComparisonModal(BuildContext context,
      Map<String, dynamic> vectorData, String petName) {
    final dimensions = (vectorData['dimensions'] as List? ?? [])
        .map((d) => d as Map<String, dynamic>)
        .toList();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, scrollController) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            children: [
              // Drag Handle
              Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),

              // Title Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: warmAmber.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.analytics_rounded,
                        color: deepBrown, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '6D Normalized Vector Comparison',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: deepBrown,
                          ),
                        ),
                        Text(
                          'Your lifestyle answers vs. $petName\'s care traits',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Legend
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: creamBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: warmAmber,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text('Your Profile',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    Row(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: deepBrown,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text('$petName Profile',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Dimensions List
              Expanded(
                child: ListView.separated(
                  controller: scrollController,
                  itemCount: dimensions.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (_, index) {
                    final item = dimensions[index];
                    final label = item['label']?.toString() ?? 'Dimension';
                    final adopterVal =
                        item['adopter_value']?.toString() ?? 'N/A';
                    final petVal = item['pet_value']?.toString() ?? 'N/A';
                    final int adopterScore =
                        (item['adopter_score'] ?? 50) as int;
                    final int petScore = (item['pet_score'] ?? 50) as int;

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.grey.shade200),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black12,
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: deepBrown,
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Adopter Row
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: warmAmber,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'You: $adopterVal',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade800,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Text(
                                (adopterScore / 100).toStringAsFixed(2),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: warmAmber,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (adopterScore.clamp(0, 100)) / 100.0,
                              minHeight: 5,
                              backgroundColor: Colors.grey.shade100,
                              valueColor:
                                  const AlwaysStoppedAnimation<Color>(warmAmber),
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Pet Row
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: deepBrown,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Pet: $petVal',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade800,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Text(
                                (petScore / 100).toStringAsFixed(2),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: deepBrown,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (petScore.clamp(0, 100)) / 100.0,
                              minHeight: 5,
                              backgroundColor: Colors.grey.shade100,
                              valueColor:
                                  const AlwaysStoppedAnimation<Color>(deepBrown),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
