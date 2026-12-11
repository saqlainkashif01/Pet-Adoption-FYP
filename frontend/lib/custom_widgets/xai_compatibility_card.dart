import 'package:flutter/material.dart';
import '../models/response_models/pet_response.dart';
import '../views/questionnaire/questionnaire_screen.dart';
import '../widgets/compatibility_breakdown_card.dart';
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

    final vectorComparison =
        matchData!['vector_comparison'] as Map<String, dynamic>?;

    return CompatibilityBreakdownCard(
      matchData: matchData,
      isLoading: false,
      initiallyExpanded: true,
      onViewVectorComparison: vectorComparison != null
          ? () => _showVectorComparisonModal(
              context, vectorComparison, pet.name ?? 'Pet')
          : null,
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
