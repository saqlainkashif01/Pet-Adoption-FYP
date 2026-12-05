import 'package:flutter/material.dart';
import '../../custom_widgets/admin_ui.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../custom_widgets/pet_match_loader.dart';
import '../../helpers/locator.dart';
import '../../services/global_service.dart';
import '../../viewModel/message_view_model.dart';
import 'welfare_checkup_model.dart';
import 'welfare_service.dart';

class WelfareMonitorScreen extends StatefulWidget {
  const WelfareMonitorScreen({super.key});

  @override
  State<WelfareMonitorScreen> createState() => _WelfareMonitorScreenState();
}

class _WelfareMonitorScreenState extends State<WelfareMonitorScreen> {
  final WelfareService _welfareService = WelfareService();
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = true;
  List<WelfareCheckup> _allCheckups = [];
  String _selectedFilter = 'All'; // 'All', 'High Risk', 'Needs Review', 'Verified', 'Flagged'
  String _searchQuery = '';

  static const Color espresso = AdminTheme.espressoDark;
  static const Color darkBrown = Color(0xFF5D1F00);
  static const Color warmAmber = AdminTheme.amberAccent;
  static const Color creamBg = Color(0xFFFDFBF7);

  @override
  void initState() {
    super.initState();
    _loadMonitorData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  bool get _isAdminUser {
    final g = locator<GlobalService>();
    final role = (g.activeRole.isNotEmpty ? g.activeRole : (g.getuser()?.role ?? ''))
        .trim()
        .toLowerCase();
    return role == 'admin';
  }

  Future<void> _handleTrustEscalation(WelfareCheckup checkup, {required bool restrict}) async {
    final actionLabel = restrict ? 'Mark Less Trusted & Restrict' : 'Restore Trusted Status';
    final adopterLabel = checkup.adopterName ?? checkup.adopterEmail ?? 'this adopter';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AdminTheme.cardSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          actionLabel,
          style: const TextStyle(color: AdminTheme.espressoDark, fontWeight: FontWeight.bold, fontSize: 17),
        ),
        content: Text(
          restrict
              ? 'Mark $adopterLabel as Less Trusted and restrict them from submitting new adoption requests due to a ${checkup.effectiveOverdueDays}-day overdue check-in?'
              : 'Restore Trusted status for $adopterLabel and allow them to submit adoption requests again?',
          style: const TextStyle(color: AdminTheme.textPrimary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel', style: TextStyle(color: AdminTheme.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: restrict ? const Color(0xFFB91C1C) : const Color(0xFF1B7F3A),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(restrict ? 'Confirm Restrict' : 'Restore Trusted'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final result = await _welfareService.updateAdopterTrustStatus(
      userId: checkup.adopterId,
      trustStatus: restrict ? 'less_trusted' : 'trusted',
      reason: restrict
          ? 'Post-adoption check-in overdue by ${checkup.effectiveOverdueDays} days (${checkup.milestoneLabel})'
          : null,
    );

    if (!mounted) return;
    if (result != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: restrict ? const Color(0xFFB91C1C) : const Color(0xFF1B7F3A),
          content: Text(
            restrict
                ? '$adopterLabel marked Less Trusted & restricted from adoptions.'
                : 'Trusted status restored for $adopterLabel.',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      );
      await _loadMonitorData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('Failed to update adopter trust status.'),
        ),
      );
    }
  }

  List<WelfareCheckup> get _filteredCheckups {
    final byStatus = switch (_selectedFilter) {
      'High Risk' => _allCheckups
          .where((c) => c.riskScore.toLowerCase() == 'high')
          .toList(),
      'Needs Review' => _allCheckups.where((c) => c.isSubmitted).toList(),
      'Verified' => _allCheckups.where((c) => c.isVerified).toList(),
      'Flagged' => _allCheckups.where((c) => c.isFlagged).toList(),
      _ => _allCheckups,
    };

    if (_searchQuery.trim().isEmpty) return byStatus;
    final q = _searchQuery.trim().toLowerCase();
    return byStatus.where((c) {
      return (c.petName ?? '').toLowerCase().contains(q) ||
          (c.adopterName ?? '').toLowerCase().contains(q) ||
          (c.adopterEmail ?? '').toLowerCase().contains(q) ||
          (c.donorName ?? '').toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final highRiskCount = _allCheckups.where((c) => c.riskScore.toLowerCase() == 'high').length;
    final submittedCount = _allCheckups.where((c) => c.isSubmitted).length;

    return Scaffold(
      backgroundColor: AdminTheme.bgCream,
      body: Column(
        children: [
          AdminHeader(
            title: 'Post-Adoption Welfare Monitor',
            onBack: () => Navigator.of(context).pop(),
            onRefresh: _loadMonitorData,
          ),
          AdminSearchBar(
            controller: _searchController,
            onChanged: (val) => setState(() => _searchQuery = val),
            onClear: () => setState(() => _searchQuery = ''),
            hintText: 'Search by pet, adopter, or donor...',
          ),
          AdminFilterChips(
            options: const [
              'All',
              'High Risk',
              'Needs Review',
              'Verified',
              'Flagged',
            ],
            selected: _selectedFilter,
            onSelected: (val) => setState(() => _selectedFilter = val),
          ),
          Expanded(
            child: _isLoading
                ? const PetMatchLoader(
                    message: 'Loading post-adoption welfare cases...')
                : RefreshIndicator(
                    color: darkBrown,
                    onRefresh: _loadMonitorData,
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _buildSummaryHeader(highRiskCount, submittedCount),
                        const SizedBox(height: 14),
                        if (_filteredCheckups.isEmpty)
                          _buildEmptyFilterState()
                        else
                          ..._filteredCheckups.map((c) => _buildCaseCard(c)),
                      ],
                    ),
                  ),
          ),
        ],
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

    return AdminCard(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      borderColor: checkup.riskScore.toLowerCase() == 'high'
          ? Colors.red.shade400
          : checkup.isFlagged
              ? Colors.red.shade300
              : checkup.isVerified
                  ? Colors.green.shade300
                  : null,
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Status Bar: Milestone, Risk Pill & Review Status Pill
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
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
                      if (checkup.isThirtyPlusDaysOverdue)
                        AdminStatusBadge(
                          label:
                              '30d+ Overdue (${checkup.effectiveOverdueDays}d)',
                          icon: Icons.gpp_bad_rounded,
                          foregroundColor: const Color(0xFFB91C1C),
                          backgroundColor: const Color(0xFFFEE2E2),
                        )
                      else if (checkup.isSevenPlusDaysOverdue)
                        AdminStatusBadge(
                          label:
                              '7d+ Overdue (${checkup.effectiveOverdueDays}d)',
                          icon: Icons.schedule_rounded,
                          foregroundColor: const Color(0xFFB45309),
                          backgroundColor: const Color(0xFFFEF3C7),
                        ),
                      AdopterTrackRecordBadge(
                        trustTier: checkup.trustTier ??
                            (checkup.isAdopterLessTrusted
                                ? 'less_trusted_7d'
                                : null),
                        completedAdoptionsCount: checkup.completedAdoptionsCount,
                        maxOverdueDays: checkup.effectiveOverdueDays > 0
                            ? checkup.effectiveOverdueDays
                            : checkup.maxOverdueDays,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AdminStatusBadge(
                  label: checkup.status,
                  foregroundColor: checkup.statusColor,
                  backgroundColor: checkup.statusColor.withValues(alpha: 0.12),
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
                  Flexible(
                    child: Text(
                      checkup.healthStatus!,
                      style: const TextStyle(fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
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
                    child: SizedBox(
                      height: 38,
                      child: OutlinedButton.icon(
                        onPressed: checkup.isFlagged ? null : () => _handleReview(checkup, 'Flagged'),
                        icon: const Icon(Icons.flag_outlined, size: 16),
                        label: const Text('Flag for Follow-Up', overflow: TextOverflow.ellipsis),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red.shade700,
                          side: BorderSide(color: Colors.red.shade300),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 38,
                      child: ElevatedButton.icon(
                        onPressed: checkup.isVerified ? null : () => _handleReview(checkup, 'Verified'),
                        icon: const Icon(Icons.check_circle_outline, size: 16),
                        label: const Text('Approve Welfare', overflow: TextOverflow.ellipsis),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade700,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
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
            if (checkup.adopterId > 0 && checkup.petId > 0) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 38,
                child: OutlinedButton.icon(
                  onPressed: () => locator<MessageViewModel>().initiateAndOpenChat(
                    petId: checkup.petId.toString(),
                    adopterId: checkup.adopterId.toString(),
                    adopterName: checkup.adopterName,
                    adopterEmail: checkup.adopterEmail,
                    petName: checkup.petName,
                  ),
                  icon: const Icon(Icons.chat_bubble_outline, size: 16),
                  label: const Text(
                    'Message Adopter',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: darkBrown,
                    side: const BorderSide(color: darkBrown),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
            if (_isAdminUser &&
                (checkup.isSevenPlusDaysOverdue || checkup.isAdopterLessTrusted)) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 38,
                child: checkup.isAdopterLessTrusted
                    ? OutlinedButton.icon(
                        onPressed: () => _handleTrustEscalation(checkup, restrict: false),
                        icon: const Icon(Icons.verified_user_outlined, size: 16),
                        label: const Text('Restore Trusted Status'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1B7F3A),
                          side: const BorderSide(color: Color(0xFF1B7F3A)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      )
                    : ElevatedButton.icon(
                        onPressed: () => _handleTrustEscalation(checkup, restrict: true),
                        icon: const Icon(Icons.block_rounded, size: 16),
                        label: const Text('Mark Less Trusted & Restrict'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFB91C1C),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
              ),
            ],
          ],
        ),
    );
  }
}
