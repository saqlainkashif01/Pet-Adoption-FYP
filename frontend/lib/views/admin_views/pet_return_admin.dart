import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../custom_widgets/admin_ui.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../custom_widgets/pet_match_loader.dart';
import '../../helpers/locator.dart';
import '../../models/pet_return_model.dart';
import '../../services/pet_return_service.dart';

class PetReturnAdminPage extends StatefulWidget {
  final int? highlightRequestId;
  final int? highlightPetId;

  const PetReturnAdminPage({
    super.key,
    this.highlightRequestId,
    this.highlightPetId,
  });

  @override
  State<PetReturnAdminPage> createState() => _PetReturnAdminPageState();
}

class _PetReturnAdminPageState extends State<PetReturnAdminPage> {
  final PetReturnService _returnService = locator<PetReturnService>();

  // Theme Palette
  static const Color espresso = Color(0xFF3D1B00);
  static const Color darkBrown = Color(0xFF5D1F00);
  static const Color warmAmber = Color(0xFFFF7700);

  bool _isLoading = true;
  List<PetReturnRequest> _allRequests = [];

  // Filter States
  String _selectedTypeFilter = 'All'; // 'All', 'return_to_donor', 'public_rehoming'
  String _selectedStatusFilter = 'All'; // 'All', 'Pending', 'Handover', 'Completed', 'Declined'
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadRequests() async {
    setState(() => _isLoading = true);
    final list = await _returnService.fetchAdminRequests(search: _searchQuery);
    if (mounted) {
      if (widget.highlightRequestId != null || widget.highlightPetId != null) {
        list.sort((a, b) {
          final aMatch = a.requestId == widget.highlightRequestId ||
              (widget.highlightPetId != null && a.petId == widget.highlightPetId);
          final bMatch = b.requestId == widget.highlightRequestId ||
              (widget.highlightPetId != null && b.petId == widget.highlightPetId);
          if (aMatch && !bMatch) return -1;
          if (!aMatch && bMatch) return 1;
          return 0;
        });
      }
      setState(() {
        _allRequests = list;
        _isLoading = false;
      });
    }
  }

  List<PetReturnRequest> get _filteredRequests {
    return _allRequests.where((req) {
      // Type Filter
      if (_selectedTypeFilter == 'return_to_donor' && !req.isReturnToDonor) {
        return false;
      }
      if (_selectedTypeFilter == 'public_rehoming' && !req.isPublicRehoming) {
        return false;
      }

      // Status Filter
      if (_selectedStatusFilter == 'Pending') {
        if (![
          'Donor Confirmation Pending',
          'Rehoming Approval Pending',
          'Listing Information Required',
          'Approved for Publication',
          'Under Review',
          'Pending',
        ].contains(req.status)) {
          return false;
        }
      } else if (_selectedStatusFilter == 'Handover') {
        if (req.status != 'Handover Pending') return false;
      } else if (_selectedStatusFilter == 'Completed') {
        if (!['Completed', 'Published'].contains(req.status)) return false;
      } else if (_selectedStatusFilter == 'Declined') {
        if (!['Donor Declined', 'Rejected', 'Cancelled'].contains(req.status)) {
          return false;
        }
      }

      // Search Query
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchesPet = req.petName.toLowerCase().contains(q) ||
            req.breed.toLowerCase().contains(q);
        final matchesAdopter =
            (req.adopter?.name ?? '').toLowerCase().contains(q);
        final matchesDonor = (req.donorName ?? '').toLowerCase().contains(q);
        final matchesId = req.requestId.toString().contains(q) ||
            req.petId.toString().contains(q);

        if (!matchesPet && !matchesAdopter && !matchesDonor && !matchesId) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  void _openRequestDetail(PetReturnRequest request) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _AdminRequestDetailModal(
        request: request,
        onActionCompleted: () {
          Navigator.pop(ctx);
          _loadRequests();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredRequests;

    return Scaffold(
      backgroundColor: AdminTheme.bgCream,
      body: Column(
        children: [
          AdminHeader(
            title: 'Return & Rehoming Requests',
            onBack: () => Navigator.pop(context),
            onRefresh: _loadRequests,
          ),
          _buildFilterAndSearchBar(),
          Expanded(
            child: _isLoading
                ? const PetMatchLoader(message: 'Loading requests...')
                : RefreshIndicator(
                    color: darkBrown,
                    onRefresh: _loadRequests,
                    child: filtered.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                            itemCount: filtered.length,
                            itemBuilder: (ctx, index) {
                              return _buildRequestCard(filtered[index]);
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterAndSearchBar() {
    const statusLabels = [
      'All',
      'Pending',
      'Handover',
      'Completed',
      'Declined',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSearchBar(
          controller: _searchController,
          onChanged: (val) => setState(() => _searchQuery = val),
          onClear: () => setState(() => _searchQuery = ''),
          hintText: 'Search by pet, adopter, donor or ID...',
        ),
        AdminFilterChips(
          options: statusLabels,
          selected: _selectedStatusFilter,
          onSelected: (val) => setState(() => _selectedStatusFilter = val),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Text(
                  'Type: ',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AdminTheme.espressoDark,
                  ),
                ),
                _buildTypeChip('All', 'All'),
                _buildTypeChip('Return to Donor', 'return_to_donor'),
                _buildTypeChip('Public Rehoming', 'public_rehoming'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTypeChip(String label, String value) {
    final isSelected = _selectedTypeFilter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => setState(() => _selectedTypeFilter = value),
        selectedColor: darkBrown,
        backgroundColor: const Color(0xFFF7F4EF),
        labelStyle: TextStyle(
          color: isSelected ? Colors.white : espresso,
          fontSize: 11,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.15),
          Center(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: warmAmber.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.assignment_turned_in_outlined,
                    size: 56,
                    color: darkBrown,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'No Return or Rehoming Requests Found',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: espresso,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Try adjusting your search query or filter chips.',
                  style: TextStyle(fontSize: 13, color: Colors.black54),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestCard(PetReturnRequest req) {
    final statusColor = req.statusColor;
    final isHighlighted = (widget.highlightRequestId != null &&
            req.requestId == widget.highlightRequestId) ||
        (widget.highlightPetId != null && req.petId == widget.highlightPetId);

    return AdminCard(
      onTap: () => _openRequestDetail(req),
      color: isHighlighted ? const Color(0xFFFFF9EE) : null,
      borderColor: isHighlighted ? AdminTheme.amberAccent : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Request ID, Type badge, Status badge
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: req.isReturnToDonor
                            ? AdminTheme.espressoDark
                            : const Color(0xFF1565C0),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        req.isReturnToDonor
                            ? 'Return to Donor'
                            : 'Public Rehoming',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Text(
                      '#${req.requestId}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AdminTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: AdminStatusBadge(
                  label: req.status,
                  foregroundColor: statusColor,
                  backgroundColor: statusColor.withValues(alpha: 0.12),
                ),
              ),
            ],
          ),
              const SizedBox(height: 10),

              // Pet Details Row
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 65,
                      height: 65,
                      child: req.petImage.isNotEmpty
                          ? AppNetworkImage(
                              imageUrl: req.petImage, fit: BoxFit.cover)
                          : Container(
                              color: const Color(0xFFF0EAE1),
                              child: const Icon(Icons.pets,
                                  color: darkBrown, size: 28),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          req.petName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: espresso,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${req.breed} • ${req.species} • Age: ${req.age.isNotEmpty ? req.age : "N/A"}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.person_outline,
                                size: 14, color: darkBrown),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Adopter: ${req.adopter?.name ?? "User #${req.currentAdopterId}"}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.black87,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            const Icon(Icons.volunteer_activism_outlined,
                                size: 14, color: warmAmber),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Original Donor: ${req.donorName ?? "User #${req.originalDonorId}"}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.black87,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Reason
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF3E0),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Reason: ${req.reason} — "${req.description}"',
                  style: const TextStyle(fontSize: 12, color: espresso),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 6),

              // Bottom row: Handover indicator & Review button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: req.isHandoverPending
                        ? Row(
                            children: [
                              const Icon(Icons.handshake_outlined,
                                  size: 14, color: Color(0xFF8E24AA)),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  req.handoverConfirmedByAdopter &&
                                          req.handoverConfirmedByReceiver
                                      ? 'Handover Confirmed'
                                      : 'Handover in progress',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF8E24AA),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 38,
                    child: FilledButton.icon(
                      onPressed: () => _openRequestDetail(req),
                      icon: const Icon(Icons.rate_review_outlined, size: 16),
                      label: const Text('Review & Manage'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AdminTheme.espressoDark,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
    );
  }
}

class _AdminRequestDetailModal extends StatefulWidget {
  final PetReturnRequest request;
  final VoidCallback onActionCompleted;

  const _AdminRequestDetailModal({
    required this.request,
    required this.onActionCompleted,
  });

  @override
  State<_AdminRequestDetailModal> createState() =>
      _AdminRequestDetailModalState();
}

class _AdminRequestDetailModalState extends State<_AdminRequestDetailModal> {
  final PetReturnService _returnService = locator<PetReturnService>();
  final TextEditingController _notesController = TextEditingController();

  bool _isBusy = false;
  bool _adminCustodyConfirmation = true;

  // Theme Palette
  static const Color espresso = Color(0xFF3D1B00);
  static const Color darkBrown = Color(0xFF5D1F00);
  static const Color amber = Color(0xFFFF9B04);
  static const Color warmAmber = Color(0xFFFF7700);

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _handleReviewAction(String action) async {
    final notes = _notesController.text.trim();

    // Confirm dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Confirm $action',
          style: const TextStyle(fontWeight: FontWeight.bold, color: espresso),
        ),
        content: Text(
          'Are you sure you want to proceed with action "$action" for request #${widget.request.requestId}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: espresso),
            child: const Text('Confirm', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isBusy = true);
    final res = await _returnService.adminReview(
      widget.request.requestId,
      action: action,
      adminNotes: notes,
    );

    if (!mounted) return;
    setState(() => _isBusy = false);

    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Action completed successfully!'),
          backgroundColor: const Color(0xFF2E7D32),
        ),
      );
      widget.onActionCompleted();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Failed to execute action'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _handleFinalize() async {
    setState(() => _isBusy = true);
    final notes = _notesController.text.trim();

    final res = await _returnService.adminFinalize(
      widget.request.requestId,
      adminHandoverConfirmation: true,
      adminPhysicalCustody: _adminCustodyConfirmation,
      notes: notes.isNotEmpty ? notes : null,
    );

    if (!mounted) return;
    setState(() => _isBusy = false);

    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Finalized successfully!'),
          backgroundColor: const Color(0xFF2E7D32),
        ),
      );
      widget.onActionCompleted();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Failed to finalize request'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final req = widget.request;
    final isReturn = req.isReturnToDonor;
    final isRehoming = req.isPublicRehoming;
    final status = req.status;

    // Determine allowed actions based on current status
    final canApprove = (isReturn &&
            ['Under Review', 'Pending', 'Donor Accepted'].contains(status)) ||
        (isRehoming &&
            ['Rehoming Approval Pending', 'Under Review', 'Pending']
                .contains(status));

    final canRequestMoreInfo = isRehoming &&
        [
          'Rehoming Approval Pending',
          'Under Review',
          'Pending',
          'Approved for Publication'
        ].contains(status);

    final canReject =
        !['Completed', 'Published', 'Rejected', 'Cancelled'].contains(status);

    final canOfferPublicRehoming = status == 'Donor Declined';

    final canFinalize = (isReturn && status == 'Handover Pending') ||
        (isRehoming && status == 'Approved for Publication');

    final bool physicalHandoverConfirmed = (req.handoverConfirmedByAdopter &&
            req.handoverConfirmedByReceiver) ||
        _adminCustodyConfirmation;

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (_, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFFDFBF7),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Title Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Request #${req.requestId}: ${req.petName}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: espresso,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: req.statusColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                      border:
                          Border.all(color: req.statusColor.withOpacity(0.6)),
                    ),
                    child: Text(
                      req.status,
                      style: TextStyle(
                        color: req.statusColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 1. Parties Overview Card
              _buildPartiesCard(),
              const SizedBox(height: 14),

              // 2. Reason & Description Card
              _buildReasonCard(),
              const SizedBox(height: 14),

              // 3. Current / Rehoming Photos
              if (req.photos.isNotEmpty) ...[
                _buildPhotosCard(),
                const SizedBox(height: 14),
              ],

              // 4. Side-by-side New Rehoming Listing Data (if public rehoming)
              if (isRehoming && req.rehomingListing != null) ...[
                _buildRehomingReviewCard(),
                const SizedBox(height: 14),
              ],

              // 5. Timeline Card
              _buildTimelineCard(),
              const SizedBox(height: 16),

              // 6. Admin Action Controls Card
              _buildAdminControlsCard(
                canApprove: canApprove,
                canRequestMoreInfo: canRequestMoreInfo,
                canReject: canReject,
                canOfferPublicRehoming: canOfferPublicRehoming,
                canFinalize: canFinalize,
                physicalHandoverConfirmed: physicalHandoverConfirmed,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPartiesCard() {
    final req = widget.request;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Parties & Adoption History',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: espresso,
            ),
          ),
          const SizedBox(height: 10),
          _row('Pet ID / Name', '#${req.petId} — ${req.petName} (${req.breed})'),
          _row('Current Adopter',
              '${req.adopter?.name ?? "User #${req.currentAdopterId}"} (ID: ${req.currentAdopterId})'),
          _row('Original Donor',
              '${req.donorName ?? "User #${req.originalDonorId}"} (ID: ${req.originalDonorId})'),
          if (req.originalAdoptionId != null)
            _row('Original Adoption ID', '#${req.originalAdoptionId}'),
          if (req.donorResponse != null)
            _row('Donor Response',
                '${req.donorResponse!.toUpperCase()} ${req.donorResponseNote != null ? '("${req.donorResponseNote}")' : ""}'),
        ],
      ),
    );
  }

  Widget _buildReasonCard() {
    final req = widget.request;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Return / Rehoming Reason',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: espresso,
            ),
          ),
          const SizedBox(height: 8),
          _row('Reason Category', req.reason),
          _row('Adopter Description', req.description),
          if (req.additionalInfo != null && req.additionalInfo!.isNotEmpty)
            _row('Additional Info', req.additionalInfo!),
        ],
      ),
    );
  }

  Widget _buildPhotosCard() {
    final req = widget.request;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Attached Photographs',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: espresso,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: req.photos.map((p) {
              return Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 80,
                      height: 80,
                      child: AppNetworkImage(
                        imageUrl: p.photoUrl,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    p.photoType,
                    style: const TextStyle(fontSize: 10, color: Colors.black54),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildRehomingReviewCard() {
    final req = widget.request;
    final listing = req.rehomingListing!;
    final d = listing.listingData;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: amber.withOpacity(0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.rate_review, color: warmAmber, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Side-by-Side Review: New Rehoming Listing',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: espresso,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: warmAmber,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  listing.listingStatus,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _comparisonRow('Pet Name', req.petName, d['pet_name']),
          _comparisonRow('Category / Type', req.species, d['animal_type']),
          _comparisonRow('Breed', req.breed, d['breed']),
          _comparisonRow('Age', req.age, d['age']),
          _comparisonRow('Gender', req.gender, d['gender']),
          _comparisonRow('Description', req.description, d['description']),
          _row('Health Info', d['health_info'] ?? 'None'),
          _row('Vaccination Info', d['vaccination_info'] ?? 'None'),
          _row('Behavior & Temperament', d['behavior_temperament'] ?? 'None'),
          _row('Current Location', d['current_location'] ?? 'None'),
          _row('Adoption Requirements', d['adoption_requirements'] ?? 'None'),
        ],
      ),
    );
  }

  Widget _comparisonRow(String field, String original, dynamic rehoming) {
    final rehomeVal = (rehoming ?? '').toString();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            field,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: espresso,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Original: $original',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'New: ${rehomeVal.isNotEmpty ? rehomeVal : original}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: darkBrown,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 8),
        ],
      ),
    );
  }

  Widget _buildTimelineCard() {
    final timeline = widget.request.statusTimeline;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Request Timeline',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: espresso,
            ),
          ),
          const SizedBox(height: 10),
          if (timeline.isEmpty)
            const Text('No timeline entries.',
                style: TextStyle(fontSize: 12, color: Colors.black54))
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: timeline.length,
              itemBuilder: (_, i) {
                final e = timeline[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 3),
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: warmAmber,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${e.status} • ${e.actorRole.toUpperCase()}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: espresso,
                              ),
                            ),
                            if (e.note.isNotEmpty)
                              Text(e.note,
                                  style: const TextStyle(
                                      fontSize: 11, color: Colors.black87)),
                            Text(
                              e.timestamp,
                              style: const TextStyle(
                                  fontSize: 10, color: Colors.black45),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildAdminControlsCard({
    required bool canApprove,
    required bool canRequestMoreInfo,
    required bool canReject,
    required bool canOfferPublicRehoming,
    required bool canFinalize,
    required bool physicalHandoverConfirmed,
  }) {
    final req = widget.request;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: darkBrown.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: espresso.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Admin Action Controls',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: espresso,
            ),
          ),
          const SizedBox(height: 10),

          // Admin notes input
          TextField(
            controller: _notesController,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'Enter admin review notes or rejection reason...',
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              filled: true,
              fillColor: const Color(0xFFFAF3E0),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (_isBusy)
            const Center(
              child: CupertinoActivityIndicator(radius: 14, color: darkBrown),
            )
          else ...[
            // Approve / Request Info / Reject Row
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (canApprove)
                  ElevatedButton.icon(
                    onPressed: () => _handleReviewAction('approve'),
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('Approve'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                if (canRequestMoreInfo)
                  ElevatedButton.icon(
                    onPressed: () => _handleReviewAction('request_more_info'),
                    icon: const Icon(Icons.edit_note, size: 16),
                    label: const Text('Request More Info'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: warmAmber,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                if (canOfferPublicRehoming)
                  ElevatedButton.icon(
                    onPressed: () =>
                        _handleReviewAction('offer_public_rehoming'),
                    icon: const Icon(Icons.public, size: 16),
                    label: const Text('Offer Public Rehoming'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1565C0),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                if (canReject)
                  OutlinedButton.icon(
                    onPressed: () => _handleReviewAction('reject'),
                    icon: const Icon(Icons.close, size: 16),
                    label: const Text('Reject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFC62828),
                      side: const BorderSide(color: Color(0xFFC62828)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
              ],
            ),

            // Handover & Finalize Section
            if (canFinalize) ...[
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 12),
              const Text(
                'Physical Handover Verification & Finalization',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: espresso,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Checkbox(
                    value: _adminCustodyConfirmation,
                    activeColor: darkBrown,
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _adminCustodyConfirmation = v);
                      }
                    },
                  ),
                  const Expanded(
                    child: Text(
                      'Admin verified physical custody / handover',
                      style: TextStyle(fontSize: 12, color: darkBrown),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: physicalHandoverConfirmed ? _handleFinalize : null,
                  icon: const Icon(Icons.done_all, size: 18),
                  label: Text(
                    req.isReturnToDonor
                        ? 'Confirm Handover & Restore to Donor'
                        : 'Confirm Handover & Publish Rehoming Listing',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E7D32),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              '$label: ',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.black54,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: espresso,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
