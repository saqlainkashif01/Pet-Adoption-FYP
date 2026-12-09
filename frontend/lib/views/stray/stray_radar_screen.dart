import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../custom_widgets/app_back_button.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../custom_widgets/pet_match_loader.dart';
import '../../helpers/current_location.dart';
import '../../helpers/locator.dart';
import '../../models/hive_models/user.dart';
import '../../models/response_models/stray_report.dart';
import '../../services/dialog_service.dart';
import '../../services/global_service.dart';
import '../../services/http_service.dart';
import '../../services/navigation_service.dart';
import '../../services/pet_discovery_service.dart';
import '../../viewModel/stray_view_model.dart';
import '../modals/detail_modal.dart';
import 'report_stray_sheet.dart';
import 'stray_report_detail_screen.dart';

class StrayRadarScreen extends StatefulWidget {
  final bool showBackButton;
  const StrayRadarScreen({super.key, this.showBackButton = true});

  @override
  State<StrayRadarScreen> createState() => _StrayRadarScreenState();
}

class _StrayRadarScreenState extends State<StrayRadarScreen> {
  final MapController _mapController = MapController();
  LatLng _center = const LatLng(31.5204, 74.3587); // Lahore
  bool _locating = false;
  bool _isMapCollapsed = false;

  static const Color espresso = Color(0xFF3D1B00);
  static const Color amber = Color(0xFFFF7700);
  static const Color warmCream = Color(0xFFFFF8EE);

  bool get _isPrivilegedRole {
    final gs = locator<GlobalService>();
    final role = gs.activeRole.trim().toLowerCase();
    return gs.isNgoUser || role == 'ngo' || role == 'admin';
  }

  String get _rolePillLabel {
    final gs = locator<GlobalService>();
    final primaryRole = (gs.getuser()?.role ?? '').trim().toLowerCase();
    final activeRole = gs.activeRole.trim().toLowerCase();
    if (primaryRole == 'admin' || activeRole == 'admin') {
      return 'Admin Oversight';
    }
    if (gs.isNgoUser || primaryRole == 'ngo' || activeRole == 'ngo') {
      return 'NGO Dispatch';
    }
    if (activeRole == 'donor') {
      return 'Donor Reports';
    }
    return 'Adopter Reports';
  }

  Future<void> _openReportStraySheet() async {
    final strayVm = context.read<StrayViewModel>();
    final res = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReportStraySheet(initialLocation: _center),
      ),
    );
    if (res == true) {
      strayVm.fetchStrays();
    }
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      _refreshCurrentUserStatus();
      final vm = context.read<StrayViewModel>();
      vm.setUserLocation(_center.latitude, _center.longitude);
      vm.fetchStrays();
      _fetchUserGps();
    });
  }

  Future<void> _refreshCurrentUserStatus() async {
    final user = locator<GlobalService>().getuser();
    if (user != null && user.userId.isNotEmpty) {
      try {
        final res = await locator<HttpService>().getData('api/users/${user.userId}');
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final body = json.decode(res.body);
          if (body['success'] == true && body['data'] != null) {
            final updatedUser = User.fromJson(Map<String, dynamic>.from(body['data']));
            locator<GlobalService>().setuser(updatedUser, resetActiveRole: false);
            if (mounted) setState(() {});
          }
        }
      } catch (_) {}
    }
  }

  Future<void> _fetchUserGps() async {
    setState(() => _locating = true);
    try {
      final pos = await CurrentLocation().getCurrentPosition();
      if (mounted) {
        final loc = LatLng(pos.latitude, pos.longitude);
        setState(() => _center = loc);
        final vm = context.read<StrayViewModel>();
        vm.setUserLocation(loc.latitude, loc.longitude);
        vm.fetchStrays();
        _mapController.move(loc, 13);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Widget _buildGradientHeader(BuildContext context, StrayViewModel vm) {
    final canPop = widget.showBackButton && Navigator.canPop(context);

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF3D1B00), Color(0xFFE67E00)],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (canPop)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: AppBackButton(color: Colors.white),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 88),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Stray Rescue Radar',
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        _rolePillLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Refresh radar',
                      icon: const Icon(Icons.refresh, color: Colors.white),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      onPressed: () => vm.fetchStrays(),
                    ),
                    IconButton(
                      tooltip: 'My location',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      icon: _locating
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CupertinoActivityIndicator(
                                color: Colors.white,
                                radius: 9,
                              ),
                            )
                          : const Icon(Icons.my_location, color: Colors.white),
                      onPressed: _fetchUserGps,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<StrayViewModel>();

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: espresso,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_alert, color: amber),
        label: const Text('+ REPORT STRAY', style: TextStyle(fontWeight: FontWeight.bold)),
        onPressed: _openReportStraySheet,
      ),
      body: Column(
        children: [
          _buildGradientHeader(context, vm),
          Expanded(
            child: RefreshIndicator(
        onRefresh: () => vm.fetchStrays(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            if (_isUnapprovedNgo())
              SliverToBoxAdapter(
                child: _buildPendingVerificationBanner(),
              ),

            // Scrollable Map Section (moves upward out of view on scroll)
            SliverToBoxAdapter(
              child: _buildMapHeader(vm),
            ),

            // Sticky Filter Bar (Radius & Triage chips pinned below the map)
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickyFilterBarDelegate(
                height: 98.0,
                child: _buildFilterRow(vm),
              ),
            ),

            if (!_isPrivilegedRole)
              SliverToBoxAdapter(
                child: _buildMyReportedStraysHeader(vm),
              ),

            // Ranked List of Stray Cards / Empty / Loading / Error
            if (vm.isLoading)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: PetMatchLoader(
                    message: _isPrivilegedRole
                        ? 'Scanning nearby radar alerts...'
                        : 'Loading your reported strays...',
                  ),
                ),
              )
            else if (vm.errorMessage != null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildErrorView(vm),
              )
            else if (vm.filteredReports.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildEmptyView(vm),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(
                  left: 12,
                  right: 12,
                  top: 8,
                  bottom: 120,
                ),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) => _buildStrayCard(vm.filteredReports[i], vm),
                    childCount: vm.filteredReports.length,
                  ),
                ),
              ),
          ],
        ),
      ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapHeader(StrayViewModel vm) {
    if (_isMapCollapsed) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: espresso,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 4)],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.radar, color: amber, size: 18),
                const SizedBox(width: 8),
                Text(
                  _isPrivilegedRole
                      ? '${vm.activeCount} Active Alerts (Map Collapsed)'
                      : '${vm.reports.length} My Reported Strays (Map Collapsed)',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            GestureDetector(
              onTap: () => setState(() => _isMapCollapsed = false),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: amber,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.unfold_more, color: Colors.white, size: 14),
                    SizedBox(width: 4),
                    Text(
                      'Expand Map',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final reports = vm.reports;

    return Stack(
      children: [
        SizedBox(
          height: 230,
          width: double.infinity,
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: 12,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.petadoption.app',
              ),
              MarkerLayer(
                markers: reports.map((report) {
                  Color pinColor;
                  if (report.isRescued || report.isListedForAdoption) {
                    pinColor = Colors.green;
                  } else if (report.isCritical) {
                    pinColor = Colors.red;
                  } else {
                    pinColor = Colors.orange;
                  }

                  return Marker(
                    point: LatLng(report.latitude, report.longitude),
                    width: 38,
                    height: 38,
                    child: GestureDetector(
                      onTap: () {
                        _showStrayQuickInfo(report);
                      },
                      child: Container(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4)],
                        ),
                        child: Icon(Icons.location_on, color: pinColor, size: 34),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),

        // Live radar badge overlay
        Positioned(
          top: 8,
          left: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: espresso.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.radar, color: amber, size: 16),
                const SizedBox(width: 6),
                Text(
                  _isPrivilegedRole
                      ? '${vm.activeCount} Active Alerts in Lahore'
                      : '${vm.reports.length} My Reported Strays',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Collapse Map pill toggle
        Positioned(
          top: 8,
          right: 12,
          child: GestureDetector(
            onTap: () => setState(() => _isMapCollapsed = true),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: espresso.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.unfold_less, color: amber, size: 14),
                  SizedBox(width: 4),
                  Text(
                    'Collapse Map',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Compact Zoom Buttons (+ / -)
        Positioned(
          bottom: 12,
          right: 12,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                    onTap: () {
                      final currentZoom = _mapController.camera.zoom;
                      _mapController.move(_mapController.camera.center, currentZoom + 1);
                    },
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(Icons.add, size: 20, color: espresso),
                    ),
                  ),
                ),
                Container(
                  height: 1,
                  width: 24,
                  color: Colors.grey.shade300,
                ),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
                    onTap: () {
                      final currentZoom = _mapController.camera.zoom;
                      _mapController.move(_mapController.camera.center, currentZoom - 1);
                    },
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(Icons.remove, size: 20, color: espresso),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterRow(StrayViewModel vm) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Radius filters
          Align(
            alignment: Alignment.centerLeft,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const Text('Radius: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  _radiusChip('All', null, vm),
                  _radiusChip('2 km', 2.0, vm),
                  _radiusChip('5 km', 5.0, vm),
                  _radiusChip('10 km', 10.0, vm),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          // Severity filters
          Align(
            alignment: Alignment.centerLeft,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const Text('Triage: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  _severityChip('All', vm),
                  _severityChip('Critical', vm),
                  _severityChip('Injured', vm),
                  _severityChip('Needs Shelter', vm),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _radiusChip(String label, double? value, StrayViewModel vm) {
    final isSelected = vm.selectedRadius == value;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        label: Text(label, style: TextStyle(fontSize: 11, color: isSelected ? Colors.white : Colors.black87)),
        selected: isSelected,
        selectedColor: espresso,
        backgroundColor: Colors.grey.shade200,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelPadding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => vm.setRadius(value),
      ),
    );
  }

  Widget _severityChip(String label, StrayViewModel vm) {
    final isSelected = vm.selectedSeverity == label;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        label: Text(label, style: TextStyle(fontSize: 11, color: isSelected ? Colors.white : Colors.black87)),
        selected: isSelected,
        selectedColor: amber,
        backgroundColor: Colors.grey.shade200,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelPadding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => vm.setSeverity(label),
      ),
    );
  }

  void _openStrayDetail(StrayReport report) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StrayReportDetailScreen(report: report),
      ),
    );
  }

  Future<void> _openPetProfile(StrayReport report) async {
    await locator<NavigationService>().pushModalBottom(
      Routes.detail_modal,
      data: DetailModal(pet: report.toPetResponse()),
    );
  }

  Widget _buildStrayCard(StrayReport report, StrayViewModel vm) {
    final bool isClaimant = vm.isCurrentUserClaimant(report);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _openStrayDetail(report),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Thumbnail
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 72,
                      height: 72,
                      color: Colors.grey.shade200,
                      child: (report.photoUrl != null && report.photoUrl!.isNotEmpty)
                          ? AppNetworkImage(imageUrl: report.photoUrl!, fit: BoxFit.cover)
                          : const Icon(Icons.pets, color: Colors.grey, size: 36),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Details
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${report.species} ${report.detectedBreed != null ? '• ${report.detectedBreed}' : ''}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: espresso),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            _buildSeverityPill(report),
                          ],
                        ),
                        const SizedBox(height: 4),

                        // Distance & Landmark
                        Row(
                          children: [
                            const Icon(Icons.near_me, size: 14, color: amber),
                            const SizedBox(width: 4),
                            Text(
                              report.distanceKm != null ? '${report.distanceKm!.toStringAsFixed(1)} km away' : 'Nearby',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: espresso),
                            ),
                            if (report.locationLabel != null && report.locationLabel!.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              const Text('•', style: TextStyle(color: Colors.grey)),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  report.locationLabel!,
                                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),

                        // Cluster Confirmation Badge
                        if (report.reportCount > 1)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade100,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.amber.shade400),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.local_fire_department, size: 13, color: Colors.amber.shade900),
                                const SizedBox(width: 4),
                                Text(
                                  'Confirmed by ${report.reportCount} sightings',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.amber.shade900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),

              if (report.description != null && report.description!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  report.description!,
                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],

              // Subtle "View Pet Profile" & "View Details ›" cues
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _openPetProfile(report),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF5EB),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFF5D2E14)
                                .withValues(alpha: 0.35),
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.pets,
                                size: 12, color: Color(0xFF5D2E14)),
                            SizedBox(width: 4),
                            Text(
                              'View Pet Profile',
                              style: TextStyle(
                                color: Color(0xFF5D2E14),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'View Details',
                          style: TextStyle(
                            color: amber,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(width: 2),
                        Icon(Icons.chevron_right, size: 14, color: amber),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 8),

              // Ownership & Action Buttons Row
              _buildActionSection(report, vm, isClaimant),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSeverityPill(StrayReport report) {
    Color bg;
    Color fg;
    String label = report.conditionSeverity;

    if (report.isRescued || report.isListedForAdoption) {
      bg = Colors.green.shade100;
      fg = Colors.green.shade900;
      label = report.isListedForAdoption ? 'In Adoption Queue' : 'Rescued';
    } else if (report.isCritical) {
      bg = Colors.red.shade100;
      fg = Colors.red.shade900;
    } else if (report.isInjured) {
      bg = Colors.orange.shade100;
      fg = Colors.orange.shade900;
    } else {
      bg = Colors.amber.shade100;
      fg = Colors.amber.shade900;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.bold, fontSize: 11)),
    );
  }

  bool _isUnapprovedNgo() {
    final user = locator<GlobalService>().getuser();
    if (user == null) return false;
    final role = (user.role ?? '').trim().toLowerCase();
    final status = (user.verificationStatus ?? '').trim().toLowerCase();
    return role == 'ngo' && status != 'verified';
  }

  Widget _buildPendingVerificationBanner() {
    return Container(
      width: double.infinity,
      color: Colors.amber.shade900,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: const Row(
        children: [
          Icon(Icons.shield_outlined, color: Colors.white, size: 18),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Pending Shelter Verification — Rescue custody claiming will unlock once approved by Admin.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionSection(StrayReport report, StrayViewModel vm, bool isClaimant) {
    final user = locator<GlobalService>().getuser();
    final role = (user?.role ?? '').trim().toLowerCase();
    final status = (user?.verificationStatus ?? '').trim().toLowerCase();
    final bool isAdmin = role == 'admin';
    final bool isNgo = role == 'ngo';
    final bool isVerifiedNgo = isNgo && status == 'verified';
    final bool isUnapprovedNgo = isNgo && !isVerifiedNgo;
    final bool canClaimRescue = isAdmin || isVerifiedNgo;

    if (report.isReported) {
      if (!isNgo && !isAdmin) {
        return _buildReporterStatusTracker(
          badgeLabel: 'Pending Rescue',
          badgeBg: Colors.amber.shade100,
          badgeFg: Colors.amber.shade900,
          icon: Icons.hourglass_top_rounded,
          progressNote: 'Waiting for a verified shelter / NGO to claim rescue.',
        );
      }
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('Status: Waiting for Rescuer', style: TextStyle(fontSize: 12, color: Colors.black54)),
          if (canClaimRescue)
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: espresso,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.handshake, size: 16, color: amber),
              label: const Text('Claim Rescue', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              onPressed: () => _handleClaimRescue(report, vm),
            )
          else if (isUnapprovedNgo)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade700, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.hourglass_top, size: 14, color: Colors.amber.shade900),
                  const SizedBox(width: 4),
                  Text(
                    'Pending Shelter Verification',
                    style: TextStyle(
                      color: Colors.amber.shade900,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    }

    if (report.isClaimed) {
      final shelterName = report.claimedByName ?? report.claimedByEmail ?? 'Verified Shelter';
      if (!isNgo && !isAdmin) {
        final awaitingPhoto = !report.hasRescuePhoto;
        return _buildReporterStatusTracker(
          badgeLabel: awaitingPhoto
              ? 'Claimed by $shelterName • Awaiting Rescue Photo'
              : 'Claimed by $shelterName',
          badgeBg: Colors.blue.shade50,
          badgeFg: Colors.blue.shade800,
          icon: Icons.shield_rounded,
          progressNote: awaitingPhoto
              ? 'NGO has claimed custody and must upload a rescue intake photo to complete the rescue.'
              : 'Rescue team has claimed custody and is attending to the animal.',
          actionButton: (awaitingPhoto && vm.isCurrentUserReporter(report))
              ? SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.deepOrange.shade800,
                      side: BorderSide(color: Colors.deepOrange.shade300),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text(
                      'Re-open Alert',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () => _confirmReopenAlert(report, vm),
                  ),
                )
              : null,
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.shield, size: 16, color: Colors.blue),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Claimed by: $shelterName',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.blue),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (isClaimant) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  flex: 1,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: espresso,
                      side: BorderSide(color: Colors.brown.shade300, width: 1.2),
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: const Text(
                      'Cancel Claim',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () => _confirmCancelClaim(report, vm),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade800,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.verified_user_rounded, size: 16),
                    label: const Text(
                      'Upload Rescue Photo & Complete Rescue',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: () => _showProofUploadDialog(report, vm),
                  ),
                ),
              ],
            ),
          ],
        ],
      );
    }

    if (report.isRescued) {
      final shelterName = report.claimedByName ?? 'Verified Shelter';
      if (!isNgo && !isAdmin) {
        return _buildReporterStatusTracker(
          badgeLabel: 'Rescued',
          badgeBg: Colors.green.shade100,
          badgeFg: Colors.green.shade900,
          icon: Icons.check_circle_rounded,
          progressNote: 'Safely rescued by $shelterName.',
        );
      }
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle, size: 16, color: Colors.green),
              const SizedBox(width: 4),
              Text(
                'Saved by $shelterName',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.green),
              ),
            ],
          ),
          if (isClaimant)
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: amber,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.pets, size: 16),
              label: const Text('List for Adoption', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              onPressed: () => _showAdoptionDialog(report, vm),
            ),
        ],
      );
    }

    if (report.isListedForAdoption) {
      if (!isNgo && !isAdmin) {
        return _buildReporterStatusTracker(
          badgeLabel: 'Listed for Adoption',
          badgeBg: Colors.green.shade100,
          badgeFg: Colors.green.shade900,
          icon: Icons.verified_rounded,
          progressNote: 'Rescued and transferred to PetMatch adoption queue.',
        );
      }
      return Row(
        children: [
          const Icon(Icons.verified, size: 16, color: Colors.green),
          const SizedBox(width: 4),
          const Expanded(
            child: Text(
              'Transferred to PetMatch Adoption Pipeline (Pending Admin Approval)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.green),
            ),
          ),
        ],
      );
    }

    if (report.isDismissed) {
      return _buildReporterStatusTracker(
        badgeLabel: 'Dismissed',
        badgeBg: Colors.grey.shade200,
        badgeFg: Colors.grey.shade800,
        icon: Icons.info_outline_rounded,
        progressNote: 'This report was closed by moderation.',
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildMyReportedStraysHeader(StrayViewModel vm) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 2),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: warmCream,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.assignment_turned_in_rounded, color: espresso, size: 20),
              const SizedBox(width: 8),
              const Text(
                'My Reported Strays',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: espresso,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: amber.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${vm.filteredReports.length}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: espresso,
                  ),
                ),
              ),
            ],
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: espresso,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              visualDensity: VisualDensity.compact,
            ),
            onPressed: _openReportStraySheet,
            icon: const Icon(Icons.add_circle_outline, size: 16, color: amber),
            label: const Text(
              '+ Report Stray',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReporterStatusTracker({
    required String badgeLabel,
    required Color badgeBg,
    required Color badgeFg,
    required IconData icon,
    required String progressNote,
    Widget? actionButton,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: warmCream,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.brown.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: badgeFg),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    badgeLabel,
                    style: TextStyle(
                      color: badgeFg,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            progressNote,
            style: const TextStyle(fontSize: 12, color: Colors.black87),
          ),
          if (actionButton != null) ...[
            const SizedBox(height: 8),
            actionButton,
          ],
        ],
      ),
    );
  }

  Future<void> _handleClaimRescue(StrayReport report, StrayViewModel vm) async {
    final user = locator<GlobalService>().getuser();
    if (user == null) {
      locator<IDialogService>().showCustomPetDialog('Please sign in first to claim rescue custody.');
      return;
    }

    final role = (user.role ?? '').trim().toLowerCase();
    final status = (user.verificationStatus ?? '').trim().toLowerCase();
    final bool isAdmin = role == 'admin';
    final bool isVerifiedNgo = role == 'ngo' && status == 'verified';

    if (!isAdmin && !isVerifiedNgo) {
      if (role == 'ngo') {
        locator<IDialogService>().showCustomPetDialog(
          'Your Animal Shelter account is currently pending Admin verification. Once approved, you will be able to claim rescues.',
        );
      } else {
        locator<IDialogService>().showCustomPetDialog(
          'Claiming rescue custody is restricted to verified Animal Shelters, NGOs, and Administrators.',
        );
      }
      return;
    }

    try {
      final success = await vm.claimRescue(report.id);
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Rescue custody claimed! Please attend to the animal and upload proof when safe.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        locator<IDialogService>().showCustomPetDialog(e.toString().replaceAll('Bad state: ', ''));
      }
    }
  }

  Future<void> _confirmReopenAlert(StrayReport report, StrayViewModel vm) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.refresh_rounded, color: amber),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Re-open Stray Alert?',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
        content: const Text(
          'If the claiming NGO has not followed through with a rescue photo, re-opening this alert will make it available for other verified shelters to claim.',
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Claimed', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: espresso,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Re-open Alert'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final success = await vm.reopenReport(report.id);
        if (success && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Stray alert re-opened for rescue'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceAll('Bad state: ', '').replaceAll('StateError: ', '')),
              backgroundColor: Colors.red.shade700,
            ),
          );
        }
      }
    }
  }

  Future<void> _confirmCancelClaim(StrayReport report, StrayViewModel vm) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: amber),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Cancel Rescue Claim?',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ],
        ),
        content: const Text(
          'Cancel Rescue Claim? This alert will become available for other shelters to claim.',
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Claim', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: espresso,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Release Claim'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final success = await vm.cancelClaim(report.id);
        if (success && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Rescue claim released'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceAll('Bad state: ', '').replaceAll('StateError: ', '')),
              backgroundColor: Colors.red.shade700,
            ),
          );
        }
      }
    }
  }

  Future<void> _showProofUploadDialog(StrayReport report, StrayViewModel vm) async {
    XFile? pickedPhoto;
    Uint8List? photoBytes;
    bool isCheckingAi = false;
    bool isSaving = false;
    String? aiConfirmation;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Submit Rescue Proof Photo'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Upload a photo of the rescued animal. PetMatch AI pet classifier will validate the animal before resolving the alert.',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  if (photoBytes != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(photoBytes!, height: 160, width: double.infinity, fit: BoxFit.cover),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (isCheckingAi)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: PetMatchLoader(message: 'AI classifier verifying proof photo...'),
                    )
                  else if (aiConfirmation != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        aiConfirmation!,
                        style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.camera_alt),
                        label: const Text('Camera'),
                        onPressed: (isCheckingAi || isSaving)
                            ? null
                            : () async {
                                final p = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 85);
                                if (p != null) {
                                  final bytes = await p.readAsBytes();
                                  setDialogState(() {
                                    pickedPhoto = p;
                                    photoBytes = bytes;
                                    isCheckingAi = true;
                                    aiConfirmation = null;
                                  });
                                  try {
                                    final ai = await PetDiscoveryService.recognize(p);
                                    final hasAnimal = (ai['species'] != null && ai['species'].toString().isNotEmpty) ||
                                        (ai['candidates'] as List? ?? []).isNotEmpty;
                                    if (!hasAnimal) {
                                      setDialogState(() {
                                        pickedPhoto = null;
                                        photoBytes = null;
                                        aiConfirmation = null;
                                      });
                                      locator<IDialogService>().showCustomPetDialog('Proof photo must clearly show the rescued animal.');
                                    } else {
                                      setDialogState(() {
                                        aiConfirmation = 'AI Verified: ${ai['species'] ?? 'Animal confirmed'}';
                                      });
                                    }
                                  } catch (_) {
                                    setDialogState(() => aiConfirmation = 'Photo recorded for validation');
                                  } finally {
                                    setDialogState(() => isCheckingAi = false);
                                  }
                                }
                              },
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.photo_library),
                        label: const Text('Gallery'),
                        onPressed: (isCheckingAi || isSaving)
                            ? null
                            : () async {
                                final p = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
                                if (p != null) {
                                  final bytes = await p.readAsBytes();
                                  setDialogState(() {
                                    pickedPhoto = p;
                                    photoBytes = bytes;
                                    isCheckingAi = true;
                                    aiConfirmation = null;
                                  });
                                  try {
                                    final ai = await PetDiscoveryService.recognize(p);
                                    final hasAnimal = (ai['species'] != null && ai['species'].toString().isNotEmpty) ||
                                        (ai['candidates'] as List? ?? []).isNotEmpty;
                                    if (!hasAnimal) {
                                      setDialogState(() {
                                        pickedPhoto = null;
                                        photoBytes = null;
                                        aiConfirmation = null;
                                      });
                                      locator<IDialogService>().showCustomPetDialog('Proof photo must clearly show the rescued animal.');
                                    } else {
                                      setDialogState(() {
                                        aiConfirmation = 'AI Verified: ${ai['species'] ?? 'Animal confirmed'}';
                                      });
                                    }
                                  } catch (_) {
                                    setDialogState(() => aiConfirmation = 'Photo recorded for validation');
                                  } finally {
                                    setDialogState(() => isCheckingAi = false);
                                  }
                                }
                              },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: isSaving ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.green.shade800),
                onPressed: (pickedPhoto == null || isCheckingAi || isSaving)
                    ? null
                    : () async {
                        setDialogState(() => isSaving = true);
                        final messenger = ScaffoldMessenger.of(context);
                        final dialogNav = Navigator.of(ctx);
                        try {
                          final ok = await vm.markRescued(
                            report.id,
                            proofFilePath: pickedPhoto?.path,
                            proofBytes: photoBytes,
                          );
                          if (ok) {
                            dialogNav.pop();
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('Stray marked as Rescued! Thank you for saving this life.'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                        } catch (e) {
                          locator<IDialogService>().showCustomPetDialog(e.toString().replaceAll('Bad state: ', ''));
                        } finally {
                          setDialogState(() => isSaving = false);
                        }
                      },
                child: const Text('Confirm Rescue'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAdoptionDialog(StrayReport report, StrayViewModel vm) async {
    final nameCtrl = TextEditingController(text: 'Rescued ${report.detectedBreed ?? report.species}');
    final descCtrl = TextEditingController(
      text: 'Rescued from ${report.locationLabel ?? 'Lahore'}. Backstory: ${report.description ?? 'Saved by verified rescuer.'}',
    );
    String selectedAge = 'Young';
    String selectedGender = 'Unknown';
    bool isSubmitting = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Bridge to Pet Adoption Pipeline'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'This transfers the rescued stray to the PetMatch Adoption queue. It will undergo Admin approval before appearing on Available Pets.',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Pet Name', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: selectedAge,
                    decoration: const InputDecoration(labelText: 'Estimated Age', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'Puppy / Kitten', child: Text('Puppy / Kitten')),
                      DropdownMenuItem(value: 'Young', child: Text('Young (under 2 yrs)')),
                      DropdownMenuItem(value: 'Adult', child: Text('Adult')),
                      DropdownMenuItem(value: 'Senior', child: Text('Senior')),
                    ],
                    onChanged: (v) => setDialogState(() => selectedAge = v ?? 'Young'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: selectedGender,
                    decoration: const InputDecoration(labelText: 'Gender', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'Male', child: Text('Male')),
                      DropdownMenuItem(value: 'Female', child: Text('Female')),
                      DropdownMenuItem(value: 'Unknown', child: Text('Unknown')),
                    ],
                    onChanged: (v) => setDialogState(() => selectedGender = v ?? 'Unknown'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Rescue Backstory', border: OutlineInputBorder()),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: isSubmitting ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: espresso),
                onPressed: isSubmitting
                    ? null
                    : () async {
                        setDialogState(() => isSubmitting = true);
                        final messenger = ScaffoldMessenger.of(context);
                        final dialogNav = Navigator.of(ctx);
                        try {
                          final ok = await vm.convertToAdoption(
                            report.id,
                            name: nameCtrl.text.trim(),
                            age: selectedAge,
                            gender: selectedGender,
                            description: descCtrl.text.trim(),
                          );
                          if (ok) {
                            dialogNav.pop();
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('Pet submitted to Adoption Approval Queue! Admin will review shortly.'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                        } catch (e) {
                          locator<IDialogService>().showCustomPetDialog(e.toString().replaceAll('Bad state: ', ''));
                        } finally {
                          setDialogState(() => isSubmitting = false);
                        }
                      },
                child: const Text('List for Adoption'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showStrayQuickInfo(StrayReport report) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${report.species} ${report.detectedBreed != null ? '• ${report.detectedBreed}' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: espresso),
                ),
                _buildSeverityPill(report),
              ],
            ),
            const SizedBox(height: 6),
            Text(report.locationLabel ?? 'Lahore', style: const TextStyle(fontSize: 13, color: Colors.black54)),
            if (report.distanceKm != null)
              Text('${report.distanceKm!.toStringAsFixed(1)} km from your search center', style: const TextStyle(fontSize: 12, color: amber, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (report.description != null)
              Text(report.description!, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: espresso,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.zoom_in, color: amber, size: 20),
                label: const Text(
                  'View Full Details & Zoomable Photo',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _openStrayDetail(report);
                },
              ),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorView(StrayViewModel vm) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            const SizedBox(height: 12),
            Text(vm.errorMessage ?? 'Error', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => vm.fetchStrays(),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyView(StrayViewModel vm) {
    if (!_isPrivilegedRole) {
      final hasAnyReports = vm.reports.isNotEmpty;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: warmCream,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: const Icon(Icons.pets_rounded, size: 44, color: amber),
              ),
              const SizedBox(height: 14),
              Text(
                hasAnyReports
                    ? 'No Reports Match This Filter'
                    : "You haven't reported any strays yet",
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: espresso),
              ),
              const SizedBox(height: 6),
              Text(
                hasAnyReports
                    ? 'Try clearing your radius or triage filter to see all of your reported strays.'
                    : 'Spot an injured or vulnerable stray? Submit a report and track rescue progress right here.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: espresso,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.add_alert_rounded, color: amber, size: 18),
                label: const Text(
                  'Report a Stray',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                onPressed: _openReportStraySheet,
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.check_circle_outline, size: 52, color: Colors.green),
            SizedBox(height: 12),
            Text(
              'No Stray Alerts in this Radius',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: espresso),
            ),
            SizedBox(height: 6),
            Text(
              'All nearby strays are either resolved or outside your radius filter. Expand the radius filter or report a new stray.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

class _StickyFilterBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;

  _StickyFilterBarDelegate({
    required this.child,
    required this.height,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(
            color: Colors.grey.shade300,
            width: 1,
          ),
        ),
        boxShadow: overlapsContent
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _StickyFilterBarDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}
