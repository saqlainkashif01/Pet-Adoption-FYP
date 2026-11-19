import 'package:flutter/material.dart';
import '../../custom_widgets/app_back_button.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../custom_widgets/pet_match_loader.dart';
import 'welfare_checkup_model.dart';
import 'welfare_service.dart';

class WelfareMonitorScreen extends StatefulWidget {
  const WelfareMonitorScreen({super.key});

  @override
  State<WelfareMonitorScreen> createState() => _WelfareMonitorScreenState();
}

class _WelfareMonitorScreenState extends State<WelfareMonitorScreen> {
  final WelfareService _welfareService = WelfareService();
  bool _isLoading = true;
  List<WelfareCheckup> _allCheckups = [];
  String _selectedFilter = 'All'; // 'All', 'High Risk', 'Pending Review', 'Verified', 'Flagged'

  static const Color espresso = Color(0xFF3D1B00);
  static const Color darkBrown = Color(0xFF5D1F00);
  static const Color warmAmber = Color(0xFFFF7700);
  static const Color creamBg = Color(0xFFFDFBF7);

  @override
  void initState() {
    super.initState();
    _loadMonitorData();
  }

  Future<void> _loadMonitorData() async {
    setState(() => _isLoading = true);
    final data = await _welfareService.fetchWelfareMonitor();
    if (mounted) {
      setState(() {
        _allCheckups = data;
        _isLoading = false;
      });
    }
  }

  Future<void> _handleReview(WelfareCheckup checkup, String newStatus) async {
    final updated = await _welfareService.reviewCheckup(
      checkupId: checkup.id,
      status: newStatus,
    );
    if (mounted) {
      if (updated != null) {
        setState(() {
          final idx = _allCheckups.indexWhere((c) => c.id == checkup.id);
          if (idx != -1) {
            _allCheckups[idx] = updated;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: darkBrown,
            content: Text(
              newStatus == 'Verified'
                  ? 'Checkup for ${checkup.petName ?? "Pet"} approved & verified.'
                  : 'Checkup flagged for welfare follow-up.',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Colors.red,
            content: Text('Failed to update status. Please try again.'),
          ),
        );
      }
    }
  }

  List<WelfareCheckup> get _filteredCheckups {
    switch (_selectedFilter) {
      case 'High Risk':
        return _allCheckups.where((c) => c.riskScore.toLowerCase() == 'high').toList();
      case 'Needs Review':
        return _allCheckups.where((c) => c.isSubmitted).toList();
      case 'Verified':
        return _allCheckups.where((c) => c.isVerified).toList();
      case 'Flagged':
        return _allCheckups.where((c) => c.isFlagged).toList();
      case 'All':
      default:
        return _allCheckups;
    }
  }

  @override
  Widget build(BuildContext context) {
    final highRiskCount = _allCheckups.where((c) => c.riskScore.toLowerCase() == 'high').length;
    final submittedCount = _allCheckups.where((c) => c.isSubmitted).length;

    return Scaffold(
      backgroundColor: creamBg,
      appBar: AppBar(
        backgroundColor: espresso,
        elevation: 0,
        leading: const AppBackButton(color: Colors.white),
        title: const Text(
          'Post-Adoption Welfare Monitor',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Refresh Monitor',
            onPressed: _loadMonitorData,
          ),
        ],
      ),
      body: _isLoading
          ? const PetMatchLoader(message: 'Loading post-adoption welfare cases...')
          : RefreshIndicator(
              color: darkBrown,
              onRefresh: _loadMonitorData,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildSummaryHeader(highRiskCount, submittedCount),
                  const SizedBox(height: 14),
                  _buildFilterBar(),
                  const SizedBox(height: 14),
                  if (_filteredCheckups.isEmpty)
                    _buildEmptyFilterState()
                  else
                    ..._filteredCheckups.map((c) => _buildCaseCard(c)),
                ],
              ),
            ),
    );
  }

  Widget _buildSummaryHeader(int highRiskCount, int submittedCount) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [espresso, warmAmber],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: espresso.withOpacity(0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Welfare Surveillance Feed',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_allCheckups.length} Total Checkups',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  decoration: BoxDecoration(
                    color: highRiskCount > 0 ? Colors.red.shade900.withOpacity(0.6) : Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: highRiskCount > 0 ? Border.all(color: Colors.red.shade300) : null,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: highRiskCount > 0 ? Colors.red.shade200 : Colors.white70,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$highRiskCount',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const Text('High Risk', style: TextStyle(color: Colors.white70, fontSize: 11)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.pending_actions, color: Colors.white70, size: 20),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$submittedCount',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const Text('Needs Review', style: TextStyle(color: Colors.white70, fontSize: 11)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar() {
    final filters = ['All', 'High Risk', 'Needs Review', 'Verified', 'Flagged'];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((f) {
          final isSelected = _selectedFilter == f;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(f),
              selected: isSelected,
              selectedColor: darkBrown,
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : darkBrown,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 12,
              ),
              onSelected: (val) {
                if (val) setState(() => _selectedFilter = f);
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildEmptyFilterState() {
    return Container(
      padding: const EdgeInsets.all(32),
      alignment: Alignment.center,
      child: Column(
        children: [
          Icon(Icons.assignment_turned_in, size: 48, color: darkBrown.withOpacity(0.3)),
          const SizedBox(height: 12),
          Text(
            'No checkups under "$_selectedFilter"',
            style: const TextStyle(fontWeight: FontWeight.bold, color: darkBrown, fontSize: 15),
          ),
        ],
      ),
    );
  }

  Widget _buildCaseCard(WelfareCheckup checkup) {
    final isPendingSubmission = checkup.isPending;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: checkup.riskScore.toLowerCase() == 'high'
              ? Colors.red.shade400
              : checkup.isFlagged
                  ? Colors.red.shade300
                  : checkup.isVerified
                      ? Colors.green.shade300
                      : Colors.black12,
          width: checkup.riskScore.toLowerCase() == 'high' || checkup.isFlagged || checkup.isVerified ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Status Bar: Milestone, Risk Pill & Review Status Pill
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: darkBrown.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        checkup.milestoneLabel,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: darkBrown),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Risk Pill
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: checkup.riskColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: checkup.riskColor.withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            checkup.riskScore.toLowerCase() == 'high'
                                ? Icons.warning_rounded
                                : Icons.shield_outlined,
                            size: 13,
                            color: checkup.riskColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${checkup.riskScore} Risk',
                            style: TextStyle(
                              color: checkup.riskColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: checkup.statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    checkup.status,
                    style: TextStyle(
                      color: checkup.statusColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Side-by-side Photo Comparison: Original Adoption Photo vs Check-In Photo
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Text(
                        'Original Listing Photo',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          height: 120,
                          width: double.infinity,
                          color: Colors.grey.shade200,
                          child: checkup.baselinePhotoUrl != null && checkup.baselinePhotoUrl!.isNotEmpty
                              ? AppNetworkImage(imageUrl: checkup.baselinePhotoUrl!, fit: BoxFit.cover)
                              : const Icon(Icons.pets, color: darkBrown, size: 36),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Text(
                        'Check-In Photo',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          height: 120,
                          width: double.infinity,
                          color: Colors.grey.shade200,
                          child: checkup.photoUrl != null && checkup.photoUrl!.isNotEmpty
                              ? AppNetworkImage(imageUrl: checkup.photoUrl!, fit: BoxFit.cover)
                              : Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.hourglass_empty, color: Colors.grey.shade400, size: 30),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Awaiting Photo',
                                        style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // AI Cosine Similarity Badge & Verification Status
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: creamBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.black12),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.auto_awesome, size: 16, color: warmAmber),
                          const SizedBox(width: 6),
                          const Text(
                            'AI Cosine Similarity:',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: darkBrown),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: checkup.aiVerificationColor.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          checkup.matchPercentage,
                          style: TextStyle(
                            color: checkup.aiVerificationColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Identity Match Status:',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                      Text(
                        checkup.aiVerificationStatus,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: checkup.aiVerificationColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Metadata: Pet Name, Breed, Adopter, Due Date & Timeliness
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pet: ${checkup.petName ?? "Adopted Pet"} (${checkup.petBreed ?? checkup.petCategory ?? "Unknown"})',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: darkBrown),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Adopter: ${checkup.adopterName ?? "Adopter"} (${checkup.adopterEmail ?? ""})',
                        style: const TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                      if (checkup.donorName != null && checkup.donorName!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Donor/NGO: ${checkup.donorName}',
                          style: const TextStyle(fontSize: 11, color: Colors.black45),
                        ),
                      ],
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Due: ${checkup.dueDate.year}-${checkup.dueDate.month.toString().padLeft(2, '0')}-${checkup.dueDate.day.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: darkBrown),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      checkup.isOverdue
                          ? 'Overdue (${checkup.daysOverdue}d)'
                          : 'On Time',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: checkup.isOverdue ? Colors.red.shade700 : Colors.green.shade700,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            if (checkup.healthStatus != null && checkup.healthStatus!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.favorite, size: 14, color: warmAmber),
                  const SizedBox(width: 4),
                  const Text('Reported Health: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  Text(checkup.healthStatus!, style: const TextStyle(fontSize: 12)),
                ],
              ),
            ],

            if (checkup.adopterNotes != null && checkup.adopterNotes!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.black12),
                ),
                child: Text(
                  'Adopter Notes: "${checkup.adopterNotes}"',
                  style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.black87),
                ),
              ),
            ],

            const SizedBox(height: 14),

            // Action Buttons: Approve Welfare Check vs Flag for Follow-Up
            if (!isPendingSubmission)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: checkup.isFlagged ? null : () => _handleReview(checkup, 'Flagged'),
                      icon: const Icon(Icons.flag_outlined, size: 16),
                      label: const Text('Flag for Follow-Up'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        side: BorderSide(color: Colors.red.shade300),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: checkup.isVerified ? null : () => _handleReview(checkup, 'Verified'),
                      icon: const Icon(Icons.check_circle_outline, size: 16),
                      label: const Text('Approve Welfare'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ],
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: darkBrown.withOpacity(0.04),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Awaiting adopter photo & health submission',
                  style: TextStyle(fontSize: 12, color: Colors.black54, fontStyle: FontStyle.italic),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
