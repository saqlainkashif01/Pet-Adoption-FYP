import 'dart:typed_data';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../custom_widgets/app_back_button.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../custom_widgets/pet_match_loader.dart';
import '../../custom_widgets/zoomable_pet_image_viewer.dart';
import '../../helpers/locator.dart';
import '../../models/hive_models/user.dart';
import '../../models/response_models/stray_report.dart';
import '../../services/dialog_service.dart';
import '../../services/global_service.dart';
import '../../services/navigation_service.dart';
import '../../services/pet_discovery_service.dart';
import '../../viewModel/stray_view_model.dart';
import '../modals/detail_modal.dart';

/// Full detail view for a Stray Alert with zoomable photo inspection,
/// map pin preview, sighting confirmation, and role-based rescue workflows.
class StrayReportDetailScreen extends StatefulWidget {
  final StrayReport report;

  const StrayReportDetailScreen({
    super.key,
    required this.report,
  });

  @override
  State<StrayReportDetailScreen> createState() => _StrayReportDetailScreenState();
}

class _StrayReportDetailScreenState extends State<StrayReportDetailScreen> {
  static const Color espresso = Color(0xFF3D1B00);
  static const Color amber = Color(0xFFFF7700);
  static const Color warmCream = Color(0xFFFFF9F2);
  static const Color darkEspresso = Color(0xFF261100);

  late StrayReport _report;
  bool _isActionInProgress = false;

  @override
  void initState() {
    super.initState();
    _report = widget.report;
  }

  StrayReport _resolveCurrentReport(StrayViewModel vm) {
    return vm.reports.firstWhere(
      (r) => r.id == _report.id,
      orElse: () => _report,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<StrayViewModel>();
    final currentReport = _resolveCurrentReport(vm);
    _report = currentReport;

    final user = locator<GlobalService>().getuser();
    final role = (user?.role ?? '').trim().toLowerCase();
    final isClaimant = vm.isCurrentUserClaimant(currentReport);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F5F1),
      appBar: AppBar(
        backgroundColor: espresso,
        elevation: 0,
        leading: const AppBackButton(color: Colors.white),
        title: Text(
          '${currentReport.species} Alert #${currentReport.id}',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              locator<NavigationService>().pushModalBottom(
                Routes.detail_modal,
                data: DetailModal(pet: currentReport.toPetResponse()),
              );
            },
            icon: const Icon(Icons.pets, color: amber, size: 18),
            label: const Text(
              'View Pet Profile',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Refresh details',
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () => vm.fetchStrays(),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomActionBar(currentReport, vm, user, role, isClaimant),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Zoomable Hero Photo Header
            _buildHeroPhotoHeader(currentReport),

            // 2. Header Badges & Core Metadata Card
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
              child: _buildHeaderBadgesCard(currentReport),
            ),

            // 3. Custody & Rescue Status Card
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: _buildCustodyStatusCard(currentReport),
            ),

            // 4. Full Report Notes & Sighting Details
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: _buildReportNotesCard(currentReport),
            ),

            // 5. Landmark & Compact Map Pin Preview
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: _buildLocationMapCard(currentReport),
            ),

            // 6. Rescue Proof Photo (if present and rescued)
            if (currentReport.rescueProofUrl != null &&
                currentReport.rescueProofUrl!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                child: _buildRescueProofCard(currentReport),
              ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // 1. HERO PHOTO HEADER (ZOOMABLE)
  // ==========================================
  Widget _buildHeroPhotoHeader(StrayReport report) {
    final hasPhoto = report.photoUrl != null && report.photoUrl!.trim().isNotEmpty;

    return Stack(
      children: [
        Container(
          width: double.infinity,
          height: 290,
          color: darkEspresso,
          child: hasPhoto
              ? GestureDetector(
                  onTap: () => _openZoomViewer([report.photoUrl!], '${report.species} Stray Photo'),
                  child: AppNetworkImage(
                    imageUrl: report.photoUrl!,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: 290,
                    placeholder: (_, __) => const Center(
                      child: CupertinoActivityIndicator(color: Colors.white, radius: 14),
                    ),
                    errorWidget: (_, __, ___) => _buildSpeciesFallbackIllustration(report),
                  ),
                )
              : _buildSpeciesFallbackIllustration(report),
        ),

        // Gradient overlay for contrast
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 60,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.4),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),

        // Bottom gradient for readability
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          height: 70,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.6),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),

        // Bottom-Right "Tap to zoom" Badge
        if (hasPhoto)
          Positioned(
            bottom: 14,
            right: 14,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _openZoomViewer([report.photoUrl!], '${report.species} Stray Photo'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: amber, width: 1.2),
                    boxShadow: const [
                      BoxShadow(color: Colors.black45, blurRadius: 6, offset: Offset(0, 2)),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.zoom_in, color: amber, size: 18),
                      SizedBox(width: 5),
                      Text(
                        'Tap to zoom',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

        // Top-left Species Tag
        Positioned(
          top: 14,
          left: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: espresso.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white24, width: 0.8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.radar, color: amber, size: 14),
                const SizedBox(width: 5),
                Text(
                  report.species.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSpeciesFallbackIllustration(StrayReport report) {
    final bool isCat = report.species.toLowerCase().contains('cat');
    return Container(
      color: const Color(0xFF2B1608),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isCat ? Icons.pets : Icons.pets_outlined,
              size: 72,
              color: amber.withValues(alpha: 0.8),
            ),
            const SizedBox(height: 10),
            Text(
              '${report.species} Alert',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'No photo uploaded by reporter',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // 2. HEADER BADGES & CORE METADATA CARD
  // ==========================================
  Widget _buildHeaderBadgesCard(StrayReport report) {
    final breedText = report.detectedBreed != null && report.detectedBreed!.trim().isNotEmpty
        ? report.detectedBreed!
        : 'Indie / Local Rescue';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.brown.shade100, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title & Breed
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${report.species} • $breedText',
                      style: const TextStyle(
                        color: espresso,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.near_me, size: 15, color: amber),
                        const SizedBox(width: 4),
                        Text(
                          report.distanceKm != null
                              ? '${report.distanceKm!.toStringAsFixed(1)} km away'
                              : 'Nearby search radius',
                          style: const TextStyle(
                            color: espresso,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              _buildTriageSeverityPill(report),
            ],
          ),

          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 12),

          // Chips Row: Sighting Confirmations + Status
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              // Sighting count pill
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: report.reportCount > 1
                      ? Colors.amber.shade100
                      : const Color(0xFFF1EAE0),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: report.reportCount > 1
                        ? Colors.amber.shade400
                        : Colors.brown.shade200,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      report.reportCount > 1
                          ? Icons.local_fire_department
                          : Icons.remove_red_eye_outlined,
                      size: 15,
                      color: report.reportCount > 1
                          ? Colors.amber.shade900
                          : espresso,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Confirmed by ${report.reportCount} ${report.reportCount == 1 ? 'sighting' : 'sightings'}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: report.reportCount > 1
                            ? Colors.amber.shade900
                            : espresso,
                      ),
                    ),
                  ],
                ),
              ),

              // Operational status pill
              _buildOperationalStatusPill(report),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTriageSeverityPill(StrayReport report) {
    Color bg;
    Color fg;
    IconData icon;

    if (report.isRescued || report.isListedForAdoption) {
      bg = const Color(0xFFE8F5E9);
      fg = const Color(0xFF2E7D32);
      icon = Icons.check_circle;
    } else if (report.isCritical) {
      bg = const Color(0xFFFFEBEE);
      fg = const Color(0xFFC62828);
      icon = Icons.warning_rounded;
    } else if (report.isInjured) {
      bg = const Color(0xFFFFF3E0);
      fg = const Color(0xFFE65100);
      icon = Icons.healing_rounded;
    } else {
      bg = const Color(0xFFFFF8E1);
      fg = const Color(0xFFF57F17);
      icon = Icons.home_work_outlined;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(
            report.conditionSeverity.toUpperCase(),
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.bold,
              fontSize: 11,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOperationalStatusPill(StrayReport report) {
    Color bg;
    Color fg;
    String label;
    IconData icon;

    if (report.isRescued || report.isListedForAdoption) {
      bg = const Color(0xFFE8F5E9);
      fg = const Color(0xFF2E7D32);
      label = report.isListedForAdoption ? 'In Adoption Queue' : 'Rescued';
      icon = Icons.verified;
    } else if (report.isClaimed) {
      bg = const Color(0xFFE3F2FD);
      fg = const Color(0xFF1565C0);
      label = 'Claimed by Shelter';
      icon = Icons.shield;
    } else if (report.isDismissed) {
      bg = Colors.grey.shade200;
      fg = Colors.grey.shade700;
      label = 'Dismissed';
      icon = Icons.cancel;
    } else {
      bg = const Color(0xFFFFF3E0);
      fg = const Color(0xFFD84315);
      label = 'Awaiting Rescue';
      icon = Icons.hourglass_top_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 3. CUSTODY & RESCUE STATUS CARD
  // ==========================================
  Widget _buildCustodyStatusCard(StrayReport report) {
    Color cardBg;
    Color borderColor;
    IconData leadingIcon;
    Color iconColor;
    String statusTitle;
    String statusDesc;

    if (report.isRescued || report.isListedForAdoption) {
      cardBg = const Color(0xFFF1F8F1);
      borderColor = const Color(0xFFC8E6C9);
      leadingIcon = Icons.verified_user_rounded;
      iconColor = const Color(0xFF2E7D32);
      statusTitle = 'Rescued & Secured';
      statusDesc = 'Rescued by ${report.claimedByName ?? report.claimedByEmail ?? 'Verified Shelter'}. Proof of safety has been documented.';
    } else if (report.isClaimed) {
      cardBg = const Color(0xFFF0F7FF);
      borderColor = const Color(0xFFBBDEFB);
      leadingIcon = Icons.shield_rounded;
      iconColor = const Color(0xFF1976D2);
      final shelterName = report.claimedByName ?? report.claimedByEmail ?? 'Animal Shelter';
      statusTitle = !report.hasRescuePhoto
          ? 'Claimed by $shelterName • Awaiting Rescue Photo'
          : 'Claimed by: $shelterName';
      String claimTime = '';
      if (report.claimedAt != null) {
        claimTime = ' on ${DateFormat('MMM d, h:mm a').format(report.claimedAt!)}';
      }
      statusDesc = 'Rescue team has claimed custody$claimTime and is actively attending to the animal.';
    } else {
      cardBg = warmCream;
      borderColor = Colors.amber.shade200;
      leadingIcon = Icons.emergency_outlined;
      iconColor = amber;
      statusTitle = 'Awaiting Rescue Custody';
      statusDesc = 'Alert is currently open and unclaimed. Any verified animal shelter or rescue NGO can claim custody immediately.';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(color: Color(0x10000000), blurRadius: 4),
              ],
            ),
            child: Icon(leadingIcon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  statusTitle,
                  style: TextStyle(
                    color: espresso,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  statusDesc,
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 4. FULL REPORT NOTES & SIGHTING DETAILS
  // ==========================================
  Widget _buildReportNotesCard(StrayReport report) {
    String formattedDate = 'Recent Sighting';
    if (report.createdAt != null) {
      formattedDate = DateFormat('MMM d, yyyy • h:mm a').format(report.createdAt!);
    }

    final reporterDisplay = report.reporterEmail.trim().isNotEmpty
        ? report.reporterEmail.trim()
        : 'Community Contributor';

    final notesText = (report.description != null && report.description!.trim().isNotEmpty)
        ? report.description!.trim()
        : 'No specific description provided by the initial reporter.';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.brown.shade100, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.notes_rounded, color: espresso, size: 18),
              SizedBox(width: 8),
              Text(
                'Report Notes & Condition',
                style: TextStyle(
                  color: espresso,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Un-truncated description
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFBF8F5),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.brown.shade100),
            ),
            child: Text(
              notesText,
              style: const TextStyle(
                color: Color(0xFF2E2015),
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Reporter info & Timestamp
          Row(
            children: [
              const Icon(Icons.person_outline, size: 14, color: Colors.black54),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Reported by $reporterDisplay',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.schedule, size: 14, color: Colors.black54),
              const SizedBox(width: 4),
              Text(
                formattedDate,
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 5. LANDMARK & COMPACT FLUTTER MAP PIN
  // ==========================================
  Widget _buildLocationMapCard(StrayReport report) {
    final locationLabel = (report.locationLabel != null && report.locationLabel!.trim().isNotEmpty)
        ? report.locationLabel!.trim()
        : 'MM Alam Road / Gulberg, Lahore';

    Color pinColor;
    if (report.isRescued || report.isListedForAdoption) {
      pinColor = Colors.green;
    } else if (report.isCritical) {
      pinColor = Colors.red;
    } else {
      pinColor = Colors.orange;
    }

    final strayPoint = LatLng(report.latitude, report.longitude);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.brown.shade100, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on, color: amber, size: 18),
              const SizedBox(width: 6),
              const Text(
                'Sighting Location Landmark',
                style: TextStyle(
                  color: espresso,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            locationLabel,
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'GPS: ${report.latitude.toStringAsFixed(5)}, ${report.longitude.toStringAsFixed(5)}',
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 11,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 12),

          // Compact Read-Only FlutterMap Pin Preview
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 175,
              width: double.infinity,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: strayPoint,
                  initialZoom: 14.5,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.none,
                  ),
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.petadoption.app',
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: strayPoint,
                        width: 44,
                        height: 44,
                        child: Container(
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(color: Colors.black38, blurRadius: 6),
                            ],
                          ),
                          child: Icon(Icons.location_on, color: pinColor, size: 36),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 6. RESCUE PROOF PHOTO (ZOOMABLE)
  // ==========================================
  Widget _buildRescueProofCard(StrayReport report) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green.shade200, width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_rounded, color: Colors.green.shade800, size: 18),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Rescue Verification Proof',
                  style: TextStyle(
                    color: espresso,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.green.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'VERIFIED',
                  style: TextStyle(
                    color: Colors.green.shade900,
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Tappable zoomable image with badge
          GestureDetector(
            onTap: () => _openZoomViewer(
              [report.rescueProofUrl!],
              'Rescue Proof - ${report.species}',
            ),
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AppNetworkImage(
                    imageUrl: report.rescueProofUrl!,
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => const Center(
                      child: CupertinoActivityIndicator(radius: 12),
                    ),
                    errorWidget: (_, __, ___) => Container(
                      height: 200,
                      color: Colors.grey.shade200,
                      child: const Center(
                        child: Icon(Icons.broken_image, size: 40, color: Colors.grey),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white30, width: 0.8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.zoom_in, color: Colors.white, size: 16),
                        SizedBox(width: 4),
                        Text(
                          'Tap to zoom',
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
          ),
        ],
      ),
    );
  }

  // ==========================================
  // ROLE-AWARE BOTTOM ACTION BAR
  // ==========================================
  Widget _buildBottomActionBar(
    StrayReport report,
    StrayViewModel vm,
    User? user,
    String role,
    bool isClaimant,
  ) {
    final status = (user?.verificationStatus ?? '').trim().toLowerCase();
    final bool isAdmin = role == 'admin';
    final bool isNgo = role == 'ngo';
    final bool isVerifiedNgo = isNgo && status == 'verified';
    final bool isUnapprovedNgo = isNgo && !isVerifiedNgo;
    final bool canClaimRescue = isAdmin || isVerifiedNgo;

    Widget actionWidget;

    // 1. NGO or Admin Roles
    if (isNgo || isAdmin) {
      if (report.isReported) {
        if (canClaimRescue) {
          actionWidget = ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: espresso,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.handshake, color: amber, size: 20),
            label: const Text(
              'Claim Rescue Custody',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            onPressed: _isActionInProgress ? null : () => _handleClaimRescue(report, vm),
          );
        } else if (isUnapprovedNgo) {
          actionWidget = Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.shade700),
            ),
            child: Row(
              children: [
                Icon(Icons.hourglass_top, color: Colors.amber.shade900, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Pending Shelter Verification: Claiming unlocks once approved by Admin.',
                    style: TextStyle(
                      color: Colors.amber.shade900,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          );
        } else {
          actionWidget = const SizedBox.shrink();
        }
      } else if (report.isClaimed) {
        if (isClaimant || isAdmin) {
          actionWidget = Row(
            children: [
              Expanded(
                flex: 1,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: espresso,
                    side: BorderSide(color: Colors.brown.shade300, width: 1.3),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text(
                    'Cancel Claim',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  onPressed: _isActionInProgress ? null : () => _confirmCancelClaim(report, vm),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade800,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.verified_user_rounded, size: 18),
                  label: const Text(
                    'Upload Rescue Photo & Complete Rescue',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: _isActionInProgress ? null : () => _showProofUploadDialog(report, vm),
                ),
              ),
            ],
          );
        } else {
          actionWidget = Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Row(
              children: [
                const Icon(Icons.shield, color: Colors.blue, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Custody active with ${report.claimedByName ?? report.claimedByEmail ?? 'another shelter'}.',
                    style: const TextStyle(
                      color: Colors.blue,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
      } else if (report.isRescued && (isClaimant || isAdmin)) {
        actionWidget = ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: amber,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.pets, size: 20),
          label: const Text(
            'Transfer to Adoption Pipeline',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          onPressed: _isActionInProgress ? null : () => _showAdoptionDialog(report, vm),
        );
      } else {
        actionWidget = Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  report.isListedForAdoption
                      ? 'Animal transferred to PetMatch adoption pipeline.'
                      : 'Animal marked as safely rescued.',
                  style: const TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        );
      }
    }
    // 2. Adopter, Donor, or Public Roles
    else {
      if (report.isReported) {
        actionWidget = ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: espresso,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          icon: const Icon(Icons.remove_red_eye_outlined, color: amber, size: 20),
          label: const Text(
            'Confirm Sighting Here',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          onPressed: _isActionInProgress ? null : () => _handleConfirmSightingDialog(report, vm),
        );
      } else if (report.isClaimed) {
        final shelterName = report.claimedByName ?? report.claimedByEmail ?? 'Verified Shelter';
        final awaitingPhoto = !report.hasRescuePhoto;
        actionWidget = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F1FC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBDD8F8)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.shield, color: Color(0xFF1976D2), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      awaitingPhoto
                          ? 'Claimed by $shelterName • Awaiting Rescue Photo'
                          : 'Rescue in progress by $shelterName',
                      style: const TextStyle(
                        color: Color(0xFF1565C0),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                if (awaitingPhoto && vm.isCurrentUserReporter(report)) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.deepOrange.shade800,
                        side: BorderSide(color: Colors.deepOrange.shade300, width: 1.2),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text(
                        'Re-open Alert',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      onPressed: _isActionInProgress ? null : () => _confirmReopenAlert(report, vm),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: espresso,
                      side: const BorderSide(color: espresso, width: 1.2),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.add_location_alt_outlined, size: 16),
                    label: const Text(
                      'Confirm Sighting',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    onPressed: _isActionInProgress ? null : () => _handleConfirmSightingDialog(report, vm),
                  ),
                ),
              ],
            ),
          ],
        );
      } else {
        actionWidget = Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.green, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Saved by ${report.claimedByName ?? 'Verified Shelter'}. Animal is safe!',
                  style: const TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        );
      }
    }

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Colors.grey.shade300, width: 1),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 8,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: actionWidget,
    );
  }

  // ==========================================
  // ACTIONS & DIALOGS
  // ==========================================
  void _openZoomViewer(List<String> urls, String title) {
    ZoomablePetImageViewer.show(
      context,
      imageUrls: urls,
      petName: title,
    );
  }

  Future<void> _handleConfirmSightingDialog(StrayReport report, StrayViewModel vm) async {
    final notesCtrl = TextEditingController();
    bool isSubmitting = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: const [
                Icon(Icons.remove_red_eye, color: amber),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Confirm Stray Sighting',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Did you see this ${report.species} near ${report.locationLabel ?? 'this location'}? Confirming sightings raises radar urgency and alerts nearby shelters.',
                    style: const TextStyle(fontSize: 13, color: Colors.black87),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Sighting Notes (Optional)',
                      hintText: 'e.g. Spotted under bridge, seems dehydrated',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: espresso),
                onPressed: isSubmitting
                    ? null
                    : () async {
                        setDialogState(() => isSubmitting = true);
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          final res = await vm.confirmSighting(
                            report,
                            notes: notesCtrl.text.trim(),
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  res['message'] ?? 'Sighting confirmed! Sighting count updated.',
                                ),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            locator<IDialogService>().showCustomPetDialog(
                              e.toString().replaceAll('Bad state: ', '').replaceAll('StateError: ', ''),
                            );
                          }
                        } finally {
                          setDialogState(() => isSubmitting = false);
                        }
                      },
                child: const Text('Confirm Sighting'),
              ),
            ],
          );
        },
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

    setState(() => _isActionInProgress = true);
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
        locator<IDialogService>().showCustomPetDialog(
          e.toString().replaceAll('Bad state: ', '').replaceAll('StateError: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionInProgress = false);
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
      setState(() => _isActionInProgress = true);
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
              content: Text(
                e.toString().replaceAll('Bad state: ', '').replaceAll('StateError: ', ''),
              ),
              backgroundColor: Colors.red.shade700,
            ),
          );
        }
      } finally {
        if (mounted) setState(() => _isActionInProgress = false);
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
      setState(() => _isActionInProgress = true);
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
              content: Text(
                e.toString().replaceAll('Bad state: ', '').replaceAll('StateError: ', ''),
              ),
              backgroundColor: Colors.red.shade700,
            ),
          );
        }
      } finally {
        if (mounted) setState(() => _isActionInProgress = false);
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
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                      child: Image.memory(
                        photoBytes!,
                        height: 160,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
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
                        style: const TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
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
                                final p = await ImagePicker().pickImage(
                                  source: ImageSource.camera,
                                  imageQuality: 85,
                                );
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
                                    final hasAnimal = (ai['species'] != null &&
                                            ai['species'].toString().isNotEmpty) ||
                                        (ai['candidates'] as List? ?? []).isNotEmpty;
                                    if (!hasAnimal) {
                                      setDialogState(() {
                                        pickedPhoto = null;
                                        photoBytes = null;
                                        aiConfirmation = null;
                                      });
                                      locator<IDialogService>().showCustomPetDialog(
                                        'Proof photo must clearly show the rescued animal.',
                                      );
                                    } else {
                                      setDialogState(() {
                                        aiConfirmation =
                                            'AI Verified: ${ai['species'] ?? 'Animal confirmed'}';
                                      });
                                    }
                                  } catch (_) {
                                    setDialogState(
                                      () => aiConfirmation = 'Photo recorded for validation',
                                    );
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
                                final p = await ImagePicker().pickImage(
                                  source: ImageSource.gallery,
                                  imageQuality: 85,
                                );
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
                                    final hasAnimal = (ai['species'] != null &&
                                            ai['species'].toString().isNotEmpty) ||
                                        (ai['candidates'] as List? ?? []).isNotEmpty;
                                    if (!hasAnimal) {
                                      setDialogState(() {
                                        pickedPhoto = null;
                                        photoBytes = null;
                                        aiConfirmation = null;
                                      });
                                      locator<IDialogService>().showCustomPetDialog(
                                        'Proof photo must clearly show the rescued animal.',
                                      );
                                    } else {
                                      setDialogState(() {
                                        aiConfirmation =
                                            'AI Verified: ${ai['species'] ?? 'Animal confirmed'}';
                                      });
                                    }
                                  } catch (_) {
                                    setDialogState(
                                      () => aiConfirmation = 'Photo recorded for validation',
                                    );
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
              TextButton(
                onPressed: isSaving ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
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
                          locator<IDialogService>().showCustomPetDialog(
                            e.toString().replaceAll('Bad state: ', '').replaceAll('StateError: ', ''),
                          );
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
    final nameCtrl = TextEditingController(
      text: 'Rescued ${report.detectedBreed ?? report.species}',
    );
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
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                    decoration: const InputDecoration(
                      labelText: 'Pet Name',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: selectedAge,
                    decoration: const InputDecoration(
                      labelText: 'Estimated Age',
                      border: OutlineInputBorder(),
                    ),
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
                    decoration: const InputDecoration(
                      labelText: 'Gender',
                      border: OutlineInputBorder(),
                    ),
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
                    decoration: const InputDecoration(
                      labelText: 'Rescue Backstory',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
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
                          locator<IDialogService>().showCustomPetDialog(
                            e.toString().replaceAll('Bad state: ', '').replaceAll('StateError: ', ''),
                          );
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
}
