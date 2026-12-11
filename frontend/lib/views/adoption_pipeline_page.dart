import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../custom_widgets/app_network_image.dart';
import '../helpers/date_formatter.dart';
import '../helpers/locator.dart';
import '../models/response_models/meetup.dart';
import '../models/response_models/message_info.dart';
import '../services/api_service.dart';
import '../services/dialog_service.dart';
import '../services/global_service.dart';
import '../services/navigation_service.dart';
import '../viewModel/message_view_model.dart';
import '../viewModel/profile_view_model.dart';
import 'modals/adoption_application_modal.dart';
import 'widgets/meetups_bottom_sheets.dart';

enum _PipelineFilter {
  all,
  requests,
  inProgress,
  completed,
  rejected,
}

enum _PipelineStage {
  pending,
  approvedNoMeetup,
  meetupActive,
  completed,
  rejected,
  withdrawn,
}

class AdoptionPipelinePage extends StatefulWidget {
  final String? initialPetId;
  final String? initialPetName;
  final int initialTabIndex;

  const AdoptionPipelinePage({
    super.key,
    this.initialPetId,
    this.initialPetName,
    this.initialTabIndex = 0,
  });

  @override
  State<AdoptionPipelinePage> createState() => _AdoptionPipelinePageState();
}

class _AdoptionPipelinePageState extends State<AdoptionPipelinePage>
    with SingleTickerProviderStateMixin {
  static const Color _bgCream = Color(0xFFFAF6F0);
  static const Color _espresso = Color(0xFF3D1B00);
  static const Color _amber = Color(0xFFE67E00);

  TabController? _tabController;
  bool _loading = true;
  String? _error;
  String? _petFilterId;
  String? _petFilterName;
  _PipelineFilter _selectedFilter = _PipelineFilter.all;
  List<Map<String, dynamic>> _applications = [];

  bool get _isNgoOrShelter {
    final gs = locator<GlobalService>();
    final active = gs.activeRole.trim().toLowerCase();
    final primary = gs.primaryRole.trim().toLowerCase();
    return gs.isNgoUser ||
        active == 'ngo' ||
        active == 'shelter' ||
        primary == 'ngo' ||
        primary == 'shelter';
  }

  bool get _isDonorMode {
    if (_isNgoOrShelter) return false;
    final active = locator<GlobalService>().activeRole.trim().toLowerCase();
    return active == 'donor';
  }

  @override
  void initState() {
    super.initState();
    locator<GlobalService>().activeRoleNotifier.addListener(_onRoleChanged);
    if (_isNgoOrShelter) {
      _tabController = TabController(
        length: 2,
        vsync: this,
        initialIndex: widget.initialTabIndex.clamp(0, 1),
      )..addListener(_onTabChanged);
    }
    _petFilterId = widget.initialPetId?.trim().isNotEmpty == true
        ? widget.initialPetId!.trim()
        : null;
    _petFilterName = widget.initialPetName;
    _loadApplications();
  }

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  void _onRoleChanged() {
    if (!mounted) return;
    if (_isNgoOrShelter && _tabController == null) {
      _tabController = TabController(
        length: 2,
        vsync: this,
        initialIndex: widget.initialTabIndex.clamp(0, 1),
      )..addListener(_onTabChanged);
    } else if (!_isNgoOrShelter && _tabController != null) {
      _tabController?.removeListener(_onTabChanged);
      _tabController?.dispose();
      _tabController = null;
    }
    setState(() {});
  }

  @override
  void dispose() {
    locator<GlobalService>().activeRoleNotifier.removeListener(_onRoleChanged);
    _tabController?.removeListener(_onTabChanged);
    _tabController?.dispose();
    super.dispose();
  }

  Future<void> _loadApplications() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profileVm = context.read<ProfileViewModel>();
      final results = await Future.wait([
        locator<IAPIService>().getAdoptionApplications(allScopes: true),
        profileVm.getMeetupByUserId().catchError((_) {}),
      ]);
      final res = results[0] as dynamic;
      if (!mounted) return;
      if (res.errorCode == 'PA0004' && res.data is List) {
        final list = (res.data as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        setState(() {
          _applications = list;
          _loading = false;
        });
      } else {
        setState(() {
          _error = 'Could not load adoption requests.';
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Error loading adoption pipeline: $e';
        _loading = false;
      });
    }
  }

  String _currentUserId() =>
      (locator<GlobalService>().getuser()?.userId ?? '').toString().trim();

  List<Map<String, dynamic>> _filtered({required bool received}) {
    final uid = _currentUserId();
    return _applications.where((app) {
      final donorId = (app['donor_id'] ?? '').toString().trim();
      final adopterId = (app['adopter_id'] ?? '').toString().trim();
      final matchesRole = received ? donorId == uid : adopterId == uid;
      if (!matchesRole) return false;
      if (_petFilterId != null) {
        final petId = (app['pet_id'] ?? '').toString().trim();
        if (petId != _petFilterId) return false;
      }
      return true;
    }).toList();
  }

  Meetup? _findMeetupForApp(
    Map<String, dynamic> app,
    List<Meetup> meets,
  ) {
    final existingId = (app['existing_meetup_id'] ?? '').toString().trim();
    if (existingId.isNotEmpty) {
      for (final m in meets) {
        if ((m.meetupId ?? '').trim() == existingId) return m;
      }
    }
    final petId = (app['pet_id'] ?? '').toString().trim();
    final donorId = (app['donor_id'] ?? '').toString().trim();
    final adopterId = (app['adopter_id'] ?? '').toString().trim();
    if (petId.isEmpty) return null;

    Meetup? fallback;
    for (final m in meets) {
      if ((m.petId ?? '').trim() == petId &&
          (m.donorId ?? '').trim() == donorId &&
          (m.adopterId ?? '').trim() == adopterId) {
        final mStatus = (m.status ?? 'proposed').toLowerCase().trim();
        if (mStatus != 'declined' && mStatus != 'cancelled') {
          return m;
        }
        fallback ??= m;
      }
    }
    return fallback;
  }

  bool _isPaidAndAwaitingPayment(Map<String, dynamic> app, Meetup? meetup) {
    final feeFromApp =
        num.tryParse(app['pet_adoption_fee_pkr']?.toString() ?? '0') ?? 0;
    final isFreeApp = app['pet_is_free'] == 1 ||
        app['pet_is_free'] == true ||
        feeFromApp <= 0;
    final isFree = meetup != null ? meetup.isFreeAdoption : isFreeApp;
    if (isFree) return false;
    if (meetup != null) return !meetup.isPaymentConfirmed;
    final pStatus =
        (app['payment_status'] ?? '').toString().toLowerCase().trim();
    return !{'approved', 'paid', 'completed', 'verified'}.contains(pStatus);
  }

  _PipelineStage _resolveStage(Map<String, dynamic> app, Meetup? meetup) {
    final status = (app['status'] ?? 'pending').toString().toLowerCase().trim();
    final meetupStatus = (meetup?.status ??
            app['meetup_status'] ??
            app['existing_meetup_status'] ??
            '')
        .toString()
        .toLowerCase()
        .trim();
    final petStatus =
        (meetup?.petStatus ?? app['pet_status'] ?? '').toString().toLowerCase().trim();
    final isAdopted = meetup?.petIsAdopted == true ||
        app['pet_is_adopted'] == 1 ||
        app['pet_is_adopted'] == true ||
        app['is_adopted'] == 1 ||
        app['is_adopted'] == true;

    if (status == 'rejected') return _PipelineStage.rejected;
    if (status == 'withdrawn' || status == 'cancelled') {
      return _PipelineStage.withdrawn;
    }

    final awaitingPayment = _isPaidAndAwaitingPayment(app, meetup);
    if (!awaitingPayment &&
        (status == 'completed' ||
            status == 'adopted' ||
            meetupStatus == 'completed' ||
            (meetup?.isCompleted == true) ||
            (status == 'approved' && (petStatus == 'adopted' || isAdopted)))) {
      return _PipelineStage.completed;
    }

    const activeMeetupStatuses = {
      'proposed',
      'scheduled',
      'confirmed',
      'reschedule_requested',
    };
    final hasActiveMeetup = meetup != null ||
        (int.tryParse(app['active_meetup_count']?.toString() ?? '0') ?? 0) > 0 ||
        app['existing_meetup_id'] != null ||
        activeMeetupStatuses.contains(meetupStatus);

    if (status == 'approved' || hasActiveMeetup) {
      return hasActiveMeetup
          ? _PipelineStage.meetupActive
          : _PipelineStage.approvedNoMeetup;
    }

    return _PipelineStage.pending;
  }

  bool _matchesFilter(
    Map<String, dynamic> app,
    _PipelineFilter filter,
    List<Meetup> meets,
  ) {
    if (filter == _PipelineFilter.all) return true;
    final meetup = _findMeetupForApp(app, meets);
    final stage = _resolveStage(app, meetup);
    switch (filter) {
      case _PipelineFilter.all:
        return true;
      case _PipelineFilter.requests:
        return stage == _PipelineStage.pending;
      case _PipelineFilter.inProgress:
        return stage == _PipelineStage.approvedNoMeetup ||
            stage == _PipelineStage.meetupActive;
      case _PipelineFilter.completed:
        return stage == _PipelineStage.completed;
      case _PipelineFilter.rejected:
        return stage == _PipelineStage.rejected;
    }
  }

  List<Map<String, dynamic>> _applySelectedFilter(
    List<Map<String, dynamic>> items,
    List<Meetup> meets,
  ) {
    if (_selectedFilter == _PipelineFilter.all) return items;
    return items
        .where((app) => _matchesFilter(app, _selectedFilter, meets))
        .toList();
  }

  String _emptyMessageForFilter({required bool received}) {
    switch (_selectedFilter) {
      case _PipelineFilter.all:
        return received
            ? 'No received adoption requests yet.'
            : 'No sent adoption requests yet.';
      case _PipelineFilter.requests:
        return 'No pending requests yet';
      case _PipelineFilter.inProgress:
        return 'No in-progress requests yet';
      case _PipelineFilter.completed:
        return 'No completed requests yet';
      case _PipelineFilter.rejected:
        return 'No rejected requests yet';
    }
  }

  ({String label, Color color}) _stageBadgeSpec(
    _PipelineStage stage,
    Meetup? meetup, {
    bool awaitingPayment = false,
  }) {
    switch (stage) {
      case _PipelineStage.pending:
        return (label: 'Request Pending', color: _amber);
      case _PipelineStage.approvedNoMeetup:
        return (
          label: 'Approved • Schedule Meetup',
          color: const Color(0xFF00796B),
        );
      case _PipelineStage.meetupActive:
        if (awaitingPayment) {
          return (
            label: 'Awaiting Payment Confirmation',
            color: const Color(0xFFD84315),
          );
        }
        final mStatus = (meetup?.status ?? '').toLowerCase().trim();
        final bothConfirmed = meetup?.isAcceptedByDonor == true &&
            meetup?.isAcceptedByAdopter == true;
        if (bothConfirmed || mStatus == 'scheduled' || mStatus == 'confirmed') {
          return (label: 'Handover Ready', color: const Color(0xFF6A1B9A));
        }
        return (label: 'Meetup Scheduled', color: _amber);
      case _PipelineStage.completed:
        return (label: 'Adopted • Completed', color: const Color(0xFF2E7D32));
      case _PipelineStage.rejected:
        return (label: 'Rejected', color: const Color(0xFFC62828));
      case _PipelineStage.withdrawn:
        return (label: 'Withdrawn', color: Colors.grey.shade700);
    }
  }

  Future<Meetup?> _fetchMeetupForApp(Map<String, dynamic> app) async {
    final cached = _findMeetupForApp(
      app,
      context.read<ProfileViewModel>().meets ?? const [],
    );
    if (cached != null) return cached;

    final petId = (app['pet_id'] ?? '').toString().trim();
    final donorId = (app['donor_id'] ?? '').toString().trim();
    final adopterId = (app['adopter_id'] ?? '').toString().trim();
    if (petId.isEmpty) return null;
    try {
      final res =
          await locator<IAPIService>().getMeetupsByPetId(Meetup(petId: petId));
      if (res.errorCode == 'PA0004' && res.data is List) {
        for (final raw in (res.data as List)) {
          if (raw is! Map) continue;
          final m = Meetup.fromJson(Map<String, dynamic>.from(raw));
          final mStatus = (m.status ?? 'proposed').toLowerCase().trim();
          if (m.petId?.toString().trim() == petId &&
              m.donorId?.toString().trim() == donorId &&
              m.adopterId?.toString().trim() == adopterId &&
              mStatus != 'declined' &&
              mStatus != 'cancelled') {
            return m;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _openApplicationModal(Map<String, dynamic> app) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AdoptionReviewModal(
        application: app,
        petOwnerId: app['pet_user_id']?.toString() ??
            app['pet_donor_id']?.toString() ??
            app['donor_id']?.toString(),
        onReviewed: _loadApplications,
      ),
    );
  }

  Future<void> _handleMeetupAndHandover(
    Map<String, dynamic> app,
    Meetup? cachedMeetup, {
    required bool received,
  }) async {
    final meetup = cachedMeetup ?? await _fetchMeetupForApp(app);
    if (!mounted) return;
    final profileVm = context.read<ProfileViewModel>();

    if (meetup != null) {
      await showSingleMeetupHandoverSheet(
        context,
        profileVm,
        meetup,
        onUpdated: _loadApplications,
      );
      return;
    }

    if (received) {
      await showScheduleMeetupSheet(
        context,
        approvedApplications: [app],
        existingMeetups: const [],
        initialApplication: app,
        existingMeetup: null,
        onSuccess: _loadApplications,
      );
      return;
    }

    locator<IDialogService>().showBeautifulToast(
      'Waiting for the pet owner to propose a meetup time.',
    );
  }

  Future<void> _openHandoverAndCheckInsSheet(
    Map<String, dynamic> app,
    Meetup? meetup, {
    required bool received,
  }) async {
    final petName = (app['pet_name'] ?? 'Pet').toString();
    final isDonorOrNgo = received || _isNgoOrShelter || _isDonorMode;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          decoration: const BoxDecoration(
            color: _bgCream,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: Colors.brown.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  children: [
                    const Icon(Icons.verified_rounded,
                        color: Color(0xFF2E7D32), size: 24),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$petName • Handover & Check-Ins',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: _espresso,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: _espresso),
                      onPressed: () => Navigator.pop(sheetCtx),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _espresso.withValues(alpha: 0.10),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.check_circle,
                              color: Color(0xFF2E7D32), size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Handover Verified • Pet Adopted',
                            style: TextStyle(
                              color: Color(0xFF2E7D32),
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      if (meetup != null) ...[
                        const SizedBox(height: 10),
                        if ((meetup.time ?? '').trim().isNotEmpty)
                          Text(
                            'Handover Date: ${formatMeetupDateTime(meetup.time)}',
                            style: const TextStyle(
                              color: _espresso,
                              fontSize: 13,
                            ),
                          ),
                        if ((meetup.location ?? '').trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Venue: ${meetup.location}',
                            style: const TextStyle(
                              color: _espresso,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: _bgCream,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.health_and_safety_outlined,
                                color: _amber, size: 16),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '7-Day & 30-Day Check-Ins Active',
                                style: TextStyle(
                                  color: _espresso,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (meetup != null) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetCtx);
                            showSingleMeetupHandoverSheet(
                              context,
                              context.read<ProfileViewModel>(),
                              meetup,
                              onUpdated: _loadApplications,
                            );
                          },
                          icon: const Icon(Icons.handshake_outlined, size: 16),
                          label: const Text('Handover Details'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _espresso,
                            side: BorderSide(
                              color: _espresso.withValues(alpha: 0.4),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetCtx);
                          locator<NavigationService>().pushNamed(
                            isDonorOrNgo
                                ? Routes.welfareMonitor
                                : Routes.postAdoptionCheckups,
                            data: null,
                            args: TransitionType.slideRight,
                          );
                        },
                        icon: const Icon(Icons.health_and_safety_outlined,
                            size: 16),
                        label: Text(
                          isDonorOrNgo ? 'Welfare Monitor' : 'Open Check-Ins',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _espresso,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openChat(
    Map<String, dynamic> app, {
    required bool received,
  }) async {
    final petId = (app['pet_id'] ?? '').toString().trim();
    final donorId = (app['donor_id'] ?? '').toString().trim();
    final adopterId = (app['adopter_id'] ?? '').toString().trim();
    final otherUserId = received ? adopterId : donorId;
    final otherName = received
        ? (app['adopter_name']?.toString() ?? 'Applicant')
        : (app['donor_name']?.toString() ?? 'Pet Owner');
    final otherEmail = received
        ? (app['adopter_email']?.toString() ?? '')
        : (app['donor_email']?.toString() ?? '');
    final otherAvatar =
        received ? app['adopter_profile_image']?.toString() : null;

    if (otherUserId.isEmpty) {
      locator<IDialogService>()
          .showBeautifulToast('Unable to open chat for this request.');
      return;
    }

    try {
      await locator<IAPIService>().unhideConversation(
        otherUserId: otherUserId,
        petId: petId.isNotEmpty ? petId : null,
      );
    } catch (_) {}

    await locator<MessageViewModel>().gotoMessagePage(MessageInfo(
      userId: otherUserId,
      name: otherName,
      email: otherEmail,
      profileImage: otherAvatar,
      petId: petId.isNotEmpty ? petId : null,
      petName: app['pet_name']?.toString(),
      petImage: app['pet_image']?.toString(),
      donorId: donorId,
      adopterId: adopterId,
      role: received ? 'donor' : 'adopter',
    ));
  }

  Widget _buildFilterChipsBar(
    List<Map<String, dynamic>> activeScopeList,
    List<Meetup> meets,
  ) {
    final specs = [
      (
        filter: _PipelineFilter.all,
        label: 'All (${activeScopeList.length})',
      ),
      (
        filter: _PipelineFilter.requests,
        label:
            'Requests (${activeScopeList.where((a) => _matchesFilter(a, _PipelineFilter.requests, meets)).length})',
      ),
      (
        filter: _PipelineFilter.inProgress,
        label:
            'In Progress (${activeScopeList.where((a) => _matchesFilter(a, _PipelineFilter.inProgress, meets)).length})',
      ),
      (
        filter: _PipelineFilter.completed,
        label:
            'Completed (${activeScopeList.where((a) => _matchesFilter(a, _PipelineFilter.completed, meets)).length})',
      ),
      (
        filter: _PipelineFilter.rejected,
        label:
            'Rejected (${activeScopeList.where((a) => _matchesFilter(a, _PipelineFilter.rejected, meets)).length})',
      ),
    ];

    return Container(
      width: double.infinity,
      color: _bgCream,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: specs.map((spec) {
            final isSelected = _selectedFilter == spec.filter;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(
                  spec.label,
                  style: TextStyle(
                    color: isSelected ? Colors.white : _espresso,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
                selected: isSelected,
                showCheckmark: false,
                selectedColor: _espresso,
                backgroundColor: _bgCream,
                side: BorderSide(
                  color: isSelected
                      ? _espresso
                      : _espresso.withValues(alpha: 0.35),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                onSelected: (_) {
                  if (_selectedFilter != spec.filter) {
                    setState(() => _selectedFilter = spec.filter);
                  }
                },
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meets = context.watch<ProfileViewModel>().meets ?? const <Meetup>[];
    final isNgoOrShelter = _isNgoOrShelter;
    final isDonorMode = _isDonorMode;
    final receivedList = _filtered(received: true);
    final sentList = _filtered(received: false);
    final activeScopeList = isNgoOrShelter
        ? ((_tabController?.index ?? 0) == 0 ? receivedList : sentList)
        : (isDonorMode ? receivedList : sentList);
    final filteredReceived = _applySelectedFilter(receivedList, meets);
    final filteredSent = _applySelectedFilter(sentList, meets);

    return Scaffold(
      backgroundColor: _bgCream,
      appBar: AppBar(
        backgroundColor: _bgCream,
        foregroundColor: _espresso,
        elevation: 0,
        title: const Text(
          'Adoption Pipeline',
          style: TextStyle(
            color: _espresso,
            fontWeight: FontWeight.bold,
          ),
        ),
        bottom: isNgoOrShelter && _tabController != null
            ? TabBar(
                controller: _tabController,
                labelColor: _espresso,
                unselectedLabelColor: const Color(0xFF8D6E63),
                indicatorColor: _amber,
                indicatorWeight: 3,
                labelStyle:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                tabs: [
                  Tab(text: 'Received Requests (${receivedList.length})'),
                  Tab(text: 'Sent Requests (${sentList.length})'),
                ],
              )
            : null,
      ),
      body: Column(
        children: [
          if (!isNgoOrShelter)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: const BoxDecoration(
                color: _bgCream,
                border: Border(
                  bottom: BorderSide(color: _amber, width: 2.5),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isDonorMode ? Icons.inbox_outlined : Icons.send_outlined,
                    size: 20,
                    color: _amber,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isDonorMode
                          ? 'Received Requests (${receivedList.length})'
                          : 'Sent Requests (${sentList.length})',
                      style: const TextStyle(
                        color: _espresso,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          _buildFilterChipsBar(activeScopeList, meets),
          if (_petFilterId != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: const Color(0xFFFFF3E0),
              child: Row(
                children: [
                  const Icon(Icons.filter_alt_outlined,
                      size: 18, color: _amber),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Filtered to ${_petFilterName?.isNotEmpty == true ? _petFilterName : 'Pet #$_petFilterId'}',
                      style: const TextStyle(
                        color: _espresso,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _petFilterId = null;
                        _petFilterName = null;
                      });
                    },
                    child: const Text(
                      'Show All',
                      style: TextStyle(
                        color: _amber,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: _amber),
                  )
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: _espresso),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: _loadApplications,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _amber,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : isNgoOrShelter && _tabController != null
                        ? TabBarView(
                            controller: _tabController,
                            children: [
                              _buildList(filteredReceived, meets,
                                  received: true),
                              _buildList(filteredSent, meets, received: false),
                            ],
                          )
                        : _buildList(
                            isDonorMode ? filteredReceived : filteredSent,
                            meets,
                            received: isDonorMode,
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(
    List<Map<String, dynamic>> items,
    List<Meetup> meets, {
    required bool received,
  }) {
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadApplications,
        color: _amber,
        child: ListView(
          children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.22),
            Icon(
              received ? Icons.inbox_outlined : Icons.send_outlined,
              size: 56,
              color: _espresso.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                _emptyMessageForFilter(received: received),
                style: TextStyle(
                  color: _espresso.withValues(alpha: 0.7),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadApplications,
      color: _amber,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        itemBuilder: (ctx, idx) =>
            _buildCard(items[idx], meets, received: received),
      ),
    );
  }

  Widget? _buildContextStrip(
    Map<String, dynamic> app,
    _PipelineStage stage,
    Meetup? meetup, {
    required bool received,
  }) {
    if (stage == _PipelineStage.approvedNoMeetup) {
      return _contextBox(
        child: Row(
          children: [
            const Icon(Icons.event_available_outlined,
                size: 16, color: Color(0xFF00796B)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                received
                    ? 'Application approved — tap Meetup & Handover to propose a time and venue.'
                    : 'Application approved — waiting for the pet owner to propose a meetup.',
                style: const TextStyle(
                  color: _espresso,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (stage == _PipelineStage.meetupActive) {
      final awaitingPayment = _isPaidAndAwaitingPayment(app, meetup);
      if (meetup == null) {
        return _contextBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.handshake_outlined, size: 16, color: _amber),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Meetup & handover in progress — tap below to view details.',
                      style: TextStyle(
                        color: _espresso,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              if (awaitingPayment) ...[
                const SizedBox(height: 6),
                const Row(
                  children: [
                    Icon(Icons.payments_outlined,
                        size: 15, color: Color(0xFFD84315)),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Awaiting Payment Confirmation',
                        style: TextStyle(
                          color: Color(0xFFD84315),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      }

      final dateStr = (meetup.time ?? '').trim().isNotEmpty
          ? formatMeetupDateTime(meetup.time)
          : 'Time pending';
      final locStr = (meetup.location ?? '').trim().isNotEmpty
          ? meetup.location!.trim()
          : 'Location pending';
      final mStatus = (meetup.status ?? 'proposed').toLowerCase().trim();
      final bothConfirmed = meetup.isAcceptedByDonor == true &&
          meetup.isAcceptedByAdopter == true;
      final subStatus = (bothConfirmed || mStatus == 'scheduled' || mStatus == 'confirmed')
          ? 'Meetup Confirmed • Ready for Handover'
          : (mStatus == 'reschedule_requested'
              ? 'Reschedule Requested • Review Proposed Time'
              : 'Meetup Proposed • Awaiting Confirmation');

      return _contextBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _contextLine(Icons.schedule_outlined, dateStr),
            const SizedBox(height: 5),
            _contextLine(Icons.location_on_outlined, locStr),
            const SizedBox(height: 6),
            Text(
              subStatus,
              style: TextStyle(
                color: bothConfirmed || mStatus == 'scheduled' || mStatus == 'confirmed'
                    ? const Color(0xFF6A1B9A)
                    : _amber,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (awaitingPayment) ...[
              const SizedBox(height: 4),
              const Row(
                children: [
                  Icon(Icons.payments_outlined,
                      size: 14, color: Color(0xFFD84315)),
                  SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Awaiting Payment Confirmation',
                      style: TextStyle(
                        color: Color(0xFFD84315),
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }

    if (stage == _PipelineStage.completed) {
      return _contextBox(
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.verified_outlined,
                    size: 16, color: Color(0xFF2E7D32)),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Handover Verified • Pet Adopted',
                    style: TextStyle(
                      color: Color(0xFF2E7D32),
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.health_and_safety_outlined,
                    size: 15, color: _amber),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '7-Day & 30-Day Check-Ins Active',
                    style: TextStyle(
                      color: _espresso,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (stage == _PipelineStage.rejected) {
      final reason = (app['rejection_reason'] ??
              app['review_notes'] ??
              meetup?.rejectionReason ??
              '')
          .toString()
          .trim();
      if (reason.isEmpty) return null;
      return _contextBox(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline, size: 16, color: Color(0xFFC62828)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Reason: $reason',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFC62828),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return null;
  }

  Widget _contextBox({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgCream,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _espresso.withValues(alpha: 0.08)),
      ),
      child: child,
    );
  }

  Widget _contextLine(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 15, color: const Color(0xFF7A5638)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _espresso,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChatIconButton(
    Map<String, dynamic> app, {
    required bool received,
  }) {
    return SizedBox(
      width: 42,
      height: 40,
      child: OutlinedButton(
        onPressed: () => _openChat(app, received: received),
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          foregroundColor: _espresso,
          side: BorderSide(color: _espresso.withValues(alpha: 0.35)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: const Icon(Icons.chat_bubble_outline, size: 18),
      ),
    );
  }

  Widget _buildActionBar(
    Map<String, dynamic> app,
    _PipelineStage stage,
    Meetup? meetup, {
    required bool received,
  }) {
    final chatBtn = _buildChatIconButton(app, received: received);

    if (stage == _PipelineStage.approvedNoMeetup ||
        stage == _PipelineStage.meetupActive) {
      return Row(
        children: [
          Expanded(
            flex: 3,
            child: ElevatedButton.icon(
              onPressed: () => _handleMeetupAndHandover(
                app,
                meetup,
                received: received,
              ),
              icon: const Icon(Icons.handshake_outlined, size: 16),
              label: const Text(
                'Meetup & Handover',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _amber,
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: OutlinedButton(
              onPressed: () => _openApplicationModal(app),
              style: OutlinedButton.styleFrom(
                foregroundColor: _espresso,
                side: BorderSide(color: _espresso.withValues(alpha: 0.35)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Application',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(width: 8),
          chatBtn,
        ],
      );
    }

    if (stage == _PipelineStage.completed) {
      return Row(
        children: [
          Expanded(
            flex: 3,
            child: ElevatedButton.icon(
              onPressed: () => _openHandoverAndCheckInsSheet(
                app,
                meetup,
                received: received,
              ),
              icon: const Icon(Icons.verified_outlined, size: 16),
              label: const Text(
                'Handover & Check-Ins',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _espresso,
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: OutlinedButton(
              onPressed: () => _openApplicationModal(app),
              style: OutlinedButton.styleFrom(
                foregroundColor: _espresso,
                side: BorderSide(color: _espresso.withValues(alpha: 0.35)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Application',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(width: 8),
          chatBtn,
        ],
      );
    }

    if (stage == _PipelineStage.rejected || stage == _PipelineStage.withdrawn) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _openApplicationModal(app),
              icon: const Icon(Icons.description_outlined, size: 16),
              label: const Text(
                'View Application',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _espresso,
                side: BorderSide(color: _espresso.withValues(alpha: 0.35)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          chatBtn,
        ],
      );
    }

    // Pending
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () => _openApplicationModal(app),
            icon: const Icon(Icons.description_outlined, size: 16),
            label: const Text(
              'View Application',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: _espresso,
              foregroundColor: _bgCream,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        chatBtn,
      ],
    );
  }

  Widget _buildCard(
    Map<String, dynamic> app,
    List<Meetup> meets, {
    required bool received,
  }) {
    final petName = (app['pet_name'] ?? 'Pet').toString();
    final petImage = app['pet_image']?.toString();
    final partyLabel = received
        ? 'Adopter: ${app['adopter_name'] ?? 'Adopter'}'
        : 'Owner: ${app['donor_name'] ?? 'Pet Owner'}';
    final meetup = _findMeetupForApp(app, meets);
    final stage = _resolveStage(app, meetup);
    final awaitingPayment = _isPaidAndAwaitingPayment(app, meetup);
    final badge = _stageBadgeSpec(
      stage,
      meetup,
      awaitingPayment: awaitingPayment,
    );
    final contextStrip =
        _buildContextStrip(app, stage, meetup, received: received);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _espresso.withValues(alpha: 0.10)),
        boxShadow: [
          BoxShadow(
            color: _espresso.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Top Header Row (Identity & Current Stage Badge)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: petImage != null && petImage.isNotEmpty
                    ? AppNetworkImage(
                        imageUrl: petImage,
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        width: 56,
                        height: 56,
                        color: const Color(0xFFFFF3E0),
                        child: const Icon(Icons.pets, color: _amber),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            petName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _espresso,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: badge.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: badge.color.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            badge.label,
                            style: TextStyle(
                              color: badge.color,
                              fontWeight: FontWeight.bold,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      partyLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF7A5638),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // 2. Middle Context Strip
          if (contextStrip != null) ...[
            const SizedBox(height: 12),
            contextStrip,
          ],

          // 3. Bottom Action Bar
          const SizedBox(height: 14),
          _buildActionBar(app, stage, meetup, received: received),
        ],
      ),
    );
  }
}
