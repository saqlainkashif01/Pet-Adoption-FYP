import 'package:flutter/material.dart';
import '../../custom_widgets/app_back_button.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../custom_widgets/pet_match_loader.dart';
import '../../helpers/locator.dart';
import '../../models/pet_return_model.dart';
import '../../models/response_models/pet_response.dart';
import '../../services/navigation_service.dart';
import '../../services/pet_return_service.dart';
import '../../viewModel/message_view_model.dart';
import '../../views/modals/detail_modal.dart';
import '../pet_return/return_status_tracker_screen.dart';

class PreviouslyDonatedPetsScreen extends StatefulWidget {
  final int initialTabIndex;
  final int? highlightPetId;
  final int? highlightRequestId;

  const PreviouslyDonatedPetsScreen({
    super.key,
    this.initialTabIndex = 0,
    this.highlightPetId,
    this.highlightRequestId,
  });

  @override
  State<PreviouslyDonatedPetsScreen> createState() =>
      _PreviouslyDonatedPetsScreenState();
}

class _PreviouslyDonatedPetsScreenState
    extends State<PreviouslyDonatedPetsScreen>
    with SingleTickerProviderStateMixin {
  final PetReturnService _returnService = locator<PetReturnService>();
  final NavigationService _navService = locator<NavigationService>();

  late TabController _tabController;
  bool _isLoading = true;
  bool _isActionLoading = false;

  List<PetReturnRequest> _donorRequests = [];
  List<PreviouslyDonatedPetItem> _donatedPets = [];

  // Theme Palette
  static const Color espresso = Color(0xFF3D1B00);
  static const Color darkBrown = Color(0xFF5D1F00);
  static const Color amber = Color(0xFFFF9B04);
  static const Color warmAmber = Color(0xFFFF7700);
  static const Color creamBg = Color(0xFFFDFBF7);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex,
    );
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final requestsFuture = _returnService.fetchDonorRequests();
    final petsFuture = _returnService.fetchDonorPreviouslyDonatedPets();

    final results = await Future.wait([requestsFuture, petsFuture]);

    if (mounted) {
      final reqs = results[0] as List<PetReturnRequest>;
      final pets = results[1] as List<PreviouslyDonatedPetItem>;
      if (widget.highlightRequestId != null || widget.highlightPetId != null) {
        reqs.sort((a, b) {
          final aMatch = a.requestId == widget.highlightRequestId ||
              (widget.highlightPetId != null && a.petId == widget.highlightPetId);
          final bMatch = b.requestId == widget.highlightRequestId ||
              (widget.highlightPetId != null && b.petId == widget.highlightPetId);
          if (aMatch && !bMatch) return -1;
          if (!aMatch && bMatch) return 1;
          return 0;
        });
      }
      if (widget.highlightPetId != null) {
        pets.sort((a, b) {
          final aMatch = a.petId == widget.highlightPetId;
          final bMatch = b.petId == widget.highlightPetId;
          if (aMatch && !bMatch) return -1;
          if (!aMatch && bMatch) return 1;
          return 0;
        });
      }
      setState(() {
        _donorRequests = reqs;
        _donatedPets = pets;
        _isLoading = false;
      });
    }
  }

  Future<void> _messageAdopter({
    required int petId,
    required int adopterId,
    String? adopterName,
    String? petName,
    String? petImage,
  }) async {
    await locator<MessageViewModel>().initiateAndOpenChat(
      petId: petId.toString(),
      adopterId: adopterId.toString(),
      adopterName: adopterName,
      petName: petName,
      petImage: petImage,
    );
  }

  Future<void> _handleDonorResponse(PetReturnRequest req, bool accept) async {
    final noteController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: creamBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          accept ? 'Accept Pet Return' : 'Decline Pet Return',
          style: TextStyle(
            color: accept ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              accept
                  ? 'Are you willing to welcome ${req.petName} back into your care? Physical handover will be scheduled.'
                  : 'Please provide a brief reason for declining the return request. The adopter will be assisted with public rehoming options.',
              style: const TextStyle(fontSize: 13, color: Colors.black87),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: noteController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText: accept
                    ? 'Optional message for adopter (e.g. Available times for handover)...'
                    : 'Reason for declining *...',
                filled: true,
                fillColor: Colors.white,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.black54)),
          ),
          ElevatedButton(
            onPressed: () {
              if (!accept && noteController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please provide a reason for declining.'),
                    backgroundColor: Colors.redAccent,
                  ),
                );
                return;
              }
              Navigator.pop(ctx, true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  accept ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
              foregroundColor: Colors.white,
            ),
            child: Text(accept ? 'Accept Return' : 'Decline Return'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isActionLoading = true);
    final res = await _returnService.respondToReturnRequest(
      req.requestId,
      response: accept ? 'accepted' : 'declined',
      note: noteController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _isActionLoading = false);

    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Response submitted successfully!'),
          backgroundColor: const Color(0xFF2E7D32),
        ),
      );
      _loadData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Failed to submit response'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  Future<void> _handleConfirmPetReceived(PetReturnRequest req) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: creamBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Confirm Pet Received (Handover)',
          style: TextStyle(color: espresso, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Confirm that you have physically received ${req.petName} back into your care?',
          style: const TextStyle(fontSize: 13, color: Colors.black87),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.black54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm Received'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isActionLoading = true);
    final res = await _returnService.confirmHandover(req.requestId);

    if (!mounted) return;
    setState(() => _isActionLoading = false);

    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Pet receipt confirmed successfully!'),
          backgroundColor: const Color(0xFF2E7D32),
        ),
      );
      _loadData();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Failed to confirm receipt'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _openPetDetail(dynamic petOrMap) {
    PetResponse petResp;
    if (petOrMap is PetResponse) {
      petResp = petOrMap;
    } else if (petOrMap is PreviouslyDonatedPetItem) {
      petResp = PetResponse(
        petId: petOrMap.petId.toString(),
        name: petOrMap.name,
        breed: petOrMap.breed,
        animal: petOrMap.species,
        category: petOrMap.species,
        age: petOrMap.age,
        gender: petOrMap.gender,
        image: petOrMap.imageUrl,
        status: petOrMap.status,
        isApproved: 'Approved',
        isLive: true,
      );
    } else if (petOrMap is Map<String, dynamic>) {
      petResp = PetResponse(
        petId: petOrMap['pet_id']?.toString() ?? '',
        name: petOrMap['name']?.toString() ?? 'Pet',
        breed: petOrMap['breed']?.toString(),
        animal: petOrMap['category']?.toString() ?? petOrMap['species']?.toString(),
        category: petOrMap['category']?.toString() ?? petOrMap['species']?.toString(),
        age: petOrMap['age'],
        gender: petOrMap['gender']?.toString(),
        image: petOrMap['image_url']?.toString(),
        status: petOrMap['status']?.toString() ?? 'available',
        isApproved: 'Approved',
        isLive: true,
      );
    } else {
      return;
    }

    _navService.pushModalBottom(
      Routes.detail_modal,
      data: DetailModal(pet: petResp),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeRequestsCount =
        _donorRequests.where((r) => r.isActive).length;

    return Scaffold(
      backgroundColor: creamBg,
      appBar: AppBar(
        backgroundColor: espresso,
        elevation: 0,
        leading: const AppBackButton(color: Colors.white),
        title: const Text(
          'Donated Pets & Returns',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Refresh',
            onPressed: _loadData,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: amber,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: const Color(0xFFF0E5D8),
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Return Requests'),
                  if (activeRequestsCount > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: const BoxDecoration(
                        color: amber,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$activeRequestsCount',
                        style: const TextStyle(
                          color: espresso,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Tab(text: 'Previously Donated Pets'),
          ],
        ),
      ),
      body: _isLoading || _isActionLoading
          ? const PetMatchLoader(message: 'Loading records...')
          : TabBarView(
              controller: _tabController,
              children: [
                _buildReturnRequestsTab(),
                _buildPreviouslyDonatedPetsTab(),
              ],
            ),
    );
  }

  Widget _buildReturnRequestsTab() {
    if (_donorRequests.isEmpty) {
      return RefreshIndicator(
        color: darkBrown,
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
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
                    'No Return Requests',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: espresso,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'When an adopter submits a request to return one of your previously donated pets, it will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: darkBrown,
      onRefresh: _loadData,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _donorRequests.length,
        itemBuilder: (ctx, index) {
          final req = _donorRequests[index];
          return _buildDonorRequestCard(req);
        },
      ),
    );
  }

  Widget _buildDonorRequestCard(PetReturnRequest req) {
    final statusColor = req.statusColor;
    final isPendingDonor = req.isDonorConfirmationPending;
    final isHandoverPending = req.isHandoverPending;
    final isHighlighted = (widget.highlightRequestId != null && req.requestId == widget.highlightRequestId) ||
        (widget.highlightPetId != null && req.petId == widget.highlightPetId);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isHighlighted ? const Color(0xFFFFF9EE) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isHighlighted
              ? amber
              : (isPendingDonor
                  ? warmAmber.withOpacity(0.8)
                  : Colors.grey.shade200),
          width: isHighlighted ? 2.0 : (isPendingDonor ? 1.5 : 1.0),
        ),
        boxShadow: [
          BoxShadow(
            color: espresso.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Image + Pet Details + Status Pill
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 75,
                    height: 75,
                    child: req.petImage.isNotEmpty
                        ? AppNetworkImage(imageUrl: req.petImage, fit: BoxFit.cover)
                        : Container(
                            color: const Color(0xFFF0EAE1),
                            child: const Icon(Icons.pets, color: darkBrown, size: 30),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              req.petName,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: espresso,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: statusColor.withOpacity(0.6)),
                            ),
                            child: Text(
                              req.status,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${req.breed} • ${req.species}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Age: ${req.age.isNotEmpty ? req.age : "N/A"} • Gender: ${req.gender}',
                        style: const TextStyle(fontSize: 11, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),

            // Return Reason Badge
            Row(
              children: [
                const Icon(Icons.help_outline_rounded,
                    size: 16, color: warmAmber),
                const SizedBox(width: 6),
                const Text(
                  'Reason: ',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: espresso,
                  ),
                ),
                Expanded(
                  child: Text(
                    req.reason,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: darkBrown,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),

            // Adopter Description (Safe, Zero private address/CNIC info)
            if (req.description.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDFBF7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Text(
                  'Adopter Note: "${req.description}"',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.black87,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],

            // Safe Adopter Profile Info
            if (req.adopter != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: Colors.grey.shade200,
                    backgroundImage: req.adopter!.profileImage != null &&
                            req.adopter!.profileImage!.isNotEmpty
                        ? NetworkImage(req.adopter!.profileImage!)
                        : null,
                    child: req.adopter!.profileImage == null ||
                            req.adopter!.profileImage!.isEmpty
                        ? const Icon(Icons.person, size: 14, color: darkBrown)
                        : null,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Adoptive Parent: ${req.adopter!.name}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: espresso,
                    ),
                  ),
                ],
              ),
            ],

            // Attached Current Condition Photos
            if (req.photos.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text(
                'Current Condition Photographs:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: espresso,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: req.photos.map((p) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 60,
                      height: 60,
                      child: AppNetworkImage(imageUrl: p.photoUrl, fit: BoxFit.cover),
                    ),
                  );
                }).toList(),
              ),
            ],

            // Action Buttons
            const SizedBox(height: 14),

            if (req.currentAdopterId > 0) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _messageAdopter(
                    petId: req.petId,
                    adopterId: req.currentAdopterId,
                    adopterName: req.adopter?.name,
                    petName: req.petName,
                    petImage: req.petImage,
                  ),
                  icon: const Icon(Icons.chat_bubble_outline, size: 16),
                  label: const Text(
                    'Message Adopter',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: espresso,
                    side: const BorderSide(color: espresso),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],

            // If Donor Confirmation Pending: Accept / Decline buttons
            if (isPendingDonor) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _handleDonorResponse(req, false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFC62828),
                        side: const BorderSide(color: Color(0xFFC62828)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Decline Return'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _handleDonorResponse(req, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E7D32),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Accept Return'),
                    ),
                  ),
                ],
              ),
            ]
            // If Handover Pending: Confirm Pet Received button
            else if (isHandoverPending) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF8E24AA).withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: const Color(0xFF8E24AA).withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.handshake_outlined,
                            size: 16, color: Color(0xFF8E24AA)),
                        const SizedBox(width: 6),
                        Text(
                          req.handoverConfirmedByReceiver
                              ? 'You confirmed pet receipt'
                              : 'Physical Handover in progress',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF8E24AA),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (!req.handoverConfirmedByReceiver)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => _handleConfirmPetReceived(req),
                          icon: const Icon(Icons.check_circle, size: 18),
                          label: const Text(
                            'Confirm Pet Received (Handover)',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF8E24AA),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          ReturnStatusTrackerScreen(initialRequest: req),
                    ),
                  );
                },
                icon: const Icon(Icons.timeline, size: 16),
                label: const Text('View Full Timeline & Status Tracker'),
                style: TextButton.styleFrom(foregroundColor: darkBrown),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviouslyDonatedPetsTab() {
    if (_donatedPets.isEmpty) {
      return RefreshIndicator(
        color: darkBrown,
        onRefresh: _loadData,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32),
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
                    child: const Icon(Icons.pets, size: 56, color: darkBrown),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'No Previously Donated Pets Yet',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: espresso,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Pets you donate that have been adopted or entered the rehoming workflow will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: darkBrown,
      onRefresh: _loadData,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _donatedPets.length,
        itemBuilder: (ctx, index) {
          final pet = _donatedPets[index];
          return _buildDonatedPetCard(pet);
        },
      ),
    );
  }

  Widget _buildDonatedPetCard(PreviouslyDonatedPetItem pet) {
    final isRelisted = pet.isRelistedRehoming;
    final hasReturn = pet.hasActiveReturnRequest;
    final isHighlighted = widget.highlightPetId != null && pet.petId == widget.highlightPetId;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isHighlighted ? const Color(0xFFFFF9EE) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isHighlighted
              ? amber
              : (isRelisted
                  ? amber.withOpacity(0.8)
                  : Colors.grey.shade200),
          width: isHighlighted ? 2.0 : (isRelisted ? 1.5 : 1.0),
        ),
        boxShadow: [
          BoxShadow(
            color: espresso.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 75,
                    height: 75,
                    child: pet.imageUrl.isNotEmpty
                        ? AppNetworkImage(imageUrl: pet.imageUrl, fit: BoxFit.cover)
                        : Container(
                            color: const Color(0xFFF0EAE1),
                            child: const Icon(Icons.pets, color: darkBrown, size: 30),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              pet.name,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: espresso,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          // Rehoming Badge or Adopted Badge
                          if (isRelisted) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFFFF9B04), Color(0xFFFF7700)],
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.autorenew,
                                      size: 12, color: Colors.white),
                                  SizedBox(width: 4),
                                  Text(
                                    'Rehoming Listing',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ] else if (pet.isAdopted) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F5E9),
                                borderRadius: BorderRadius.circular(12),
                                border:
                                    Border.all(color: const Color(0xFFA5D6A7)),
                              ),
                              child: const Text(
                                'Adopted',
                                style: TextStyle(
                                  color: Color(0xFF2E7D32),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${pet.breed} • ${pet.species}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Age: ${pet.age.isNotEmpty ? pet.age : "N/A"} • Gender: ${pet.gender}',
                        style: const TextStyle(fontSize: 11, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (hasReturn) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: warmAmber.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: warmAmber.withOpacity(0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: warmAmber, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Active Return/Rehoming Status: ${pet.activeReturnRequest?.status}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: darkBrown,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),

            // Adoption & Rehoming History Timeline
            const Text(
              'Adoption & Rehoming History Timeline:',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: espresso,
              ),
            ),
            const SizedBox(height: 8),

            _buildHistoryTimeline(pet),

            if (pet.adoptions.isNotEmpty) ...[
              Builder(
                builder: (context) {
                  final latestAdopt = pet.adoptions.first;
                  final rawAdopterId = latestAdopt['adopter_id'] ??
                      latestAdopt['adopter']?['user_id'];
                  final adopterId = rawAdopterId is int
                      ? rawAdopterId
                      : int.tryParse(rawAdopterId?.toString() ?? '') ?? 0;
                  if (adopterId <= 0) return const SizedBox.shrink();
                  final adopterName =
                      latestAdopt['adopter']?['name']?.toString();
                  return Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _messageAdopter(
                          petId: pet.petId,
                          adopterId: adopterId,
                          adopterName: adopterName,
                          petName: pet.name,
                          petImage: pet.imageUrl,
                        ),
                        icon: const Icon(Icons.chat_bubble_outline, size: 16),
                        label: const Text(
                          'Message Adopter',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: espresso,
                          side: const BorderSide(color: espresso),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],

            // Action: View Rehoming Listing
            if (isRelisted && pet.rehomingPet != null) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _openPetDetail(pet.rehomingPet!),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text(
                    'View New Rehoming Listing',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: espresso,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryTimeline(PreviouslyDonatedPetItem pet) {
    final List<Widget> events = [];

    // Event 1: Initial Listing / Creation
    if (pet.createdAt.isNotEmpty) {
      final dateStr = pet.createdAt.length >= 10
          ? pet.createdAt.substring(0, 10)
          : pet.createdAt;
      events.add(_buildTimelineItem(
        title: 'Initial Pet Donation / Listing',
        subtitle: 'Listed by original donor for adoption',
        date: dateStr,
        icon: Icons.add_circle_outline,
        color: darkBrown,
      ));
    }

    // Event 2: Adoptions
    for (final adopt in pet.adoptions) {
      final adopterName = adopt['adopter']?['name'] ?? 'Adoptive Parent';
      final dateStr = (adopt['created_at']?.toString() ?? '');
      events.add(_buildTimelineItem(
        title: 'Adoption Completed',
        subtitle: 'Adopted by $adopterName',
        date: dateStr.length >= 10 ? dateStr.substring(0, 10) : dateStr,
        icon: Icons.favorite,
        color: const Color(0xFF2E7D32),
      ));
    }

    // Event 3: Return requests & Rehoming
    for (final ret in pet.returnRequests) {
      final isReturn = ret.isReturnToDonor;
      events.add(_buildTimelineItem(
        title: isReturn
            ? 'Return to Donor Requested'
            : 'Public Rehoming Requested',
        subtitle: 'Reason: ${ret.reason} • Status: ${ret.status}',
        date: ret.createdAt.length >= 10
            ? ret.createdAt.substring(0, 10)
            : ret.createdAt,
        icon: isReturn ? Icons.assignment_return : Icons.public,
        color: ret.statusColor,
      ));
    }

    // Event 4: Rehoming Listing Published
    if (pet.isRelistedRehoming) {
      events.add(_buildTimelineItem(
        title: 'Rehoming Listing Published',
        subtitle: 'Pet successfully published as a public rehoming profile',
        date: '',
        icon: Icons.verified,
        color: warmAmber,
      ));
    }

    if (events.isEmpty) {
      return const Text(
        'No adoption history records recorded yet.',
        style: TextStyle(fontSize: 12, color: Colors.black54),
      );
    }

    return Column(children: events);
  }

  Widget _buildTimelineItem({
    required String title,
    required String subtitle,
    required String date,
    required IconData icon,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 14, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    if (date.isNotEmpty)
                      Text(
                        date,
                        style: const TextStyle(
                            fontSize: 11, color: Colors.black45),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 11, color: Colors.black87),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
