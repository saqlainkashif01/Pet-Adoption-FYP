import 'package:flutter/material.dart';
import '../custom_widgets/pet_match_loader.dart';

class CompatibilityBreakdownCard extends StatelessWidget {
  final Map<String, dynamic>? matchData;
  final bool isLoading;
  final bool initiallyExpanded;
  final VoidCallback? onViewVectorComparison;

  const CompatibilityBreakdownCard({
    super.key,
    required this.matchData,
    this.isLoading = false,
    this.initiallyExpanded = true,
    this.onViewVectorComparison,
  });

  static const Color espresso = Color(0xFF3D1C06);
  static const Color deepBrown = Color(0xFF522501);
  static const Color warmAmber = Color(0xFFF7992C);
  static const Color darkAmber = Color(0xFFE65100);
  static const Color creamBg = Color(0xFFFFF8F2);
  static const Color cardBorder = Color(0xFFEADBCE);

  int _toInt(dynamic value, int fallback) {
    if (value is num) return value.round();
    final parsed = double.tryParse(value?.toString() ?? '');
    return parsed?.round() ?? fallback;
  }

  List<String> _toStringList(dynamic value) {
    if (value is List) {
      return value
          .map((e) => e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }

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

    if (matchData == null) {
      return const SizedBox.shrink();
    }

    final match = matchData!;
    final int matchScore =
        _toInt(match['match_score'] ?? match['score'], 0);
    final subScores =
        (match['sub_scores'] as Map<String, dynamic>?) ?? <String, dynamic>{};

    final int spaceFit = _toInt(
      subScores['space_fit'] ?? match['livingSpace'] ?? match['space_fit'],
      50,
    );
    final int lifestyleEnergy = _toInt(
      subScores['lifestyle_energy'] ??
          match['energyLifestyle'] ??
          match['lifestyle_energy'],
      50,
    );
    final int careSchedule = _toInt(
      subScores['care_schedule'] ??
          match['careSchedule'] ??
          match['care_schedule'],
      50,
    );
    final int householdSafety = _toInt(
      subScores['household_safety'] ??
          match['householdSafety'] ??
          match['household_safety'],
      50,
    );

    final List<String> reasons = _toStringList(
      match['match_reasons'] ?? match['reasons'] ?? match['strengths'],
    );
    final List<String> cautions = _toStringList(
      match['caution_notes'] ?? match['cautions'],
    );

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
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
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          childrenPadding:
              const EdgeInsets.only(left: 16, right: 16, bottom: 18),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: warmAmber.withValues(alpha: 0.18),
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
                    ? const [Color(0xFF2E7D32), Color(0xFF43A047)]
                    : matchScore >= 50
                        ? const [warmAmber, darkAmber]
                        : const [Color(0xFFC62828), Color(0xFFD32F2F)],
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
                  final bool isBoosted =
                      reason.toLowerCase().contains('favorite') ||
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
                        Flexible(
                          child: Text(
                            reason,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isBoosted
                                  ? const Color(0xFFBF360C)
                                  : const Color(0xFF1B5E20),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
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
            if (onViewVectorComparison != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: deepBrown,
                    side: const BorderSide(
                        color: Color(0xFF8D6E63), width: 1.2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                  ),
                  onPressed: onViewVectorComparison,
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
            backgroundColor: color.withValues(alpha: 0.14),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
