import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../custom_widgets/admin_ui.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../custom_widgets/pet_match_loader.dart';
import '../../helpers/locator.dart';
import '../../models/response_models/stray_report.dart';
import '../../services/dialog_service.dart';
import '../../viewModel/stray_view_model.dart';
import '../stray/stray_report_detail_screen.dart';

class AdminStrayMonitorScreen extends StatefulWidget {
  final String? initialFilter;
  const AdminStrayMonitorScreen({super.key, this.initialFilter});

  @override
  State<AdminStrayMonitorScreen> createState() => _AdminStrayMonitorScreenState();
}

class _AdminStrayMonitorScreenState extends State<AdminStrayMonitorScreen> {
  late String _selectedStatusFilter;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  static const Color espresso = AdminTheme.espressoDark;

  @override
  void initState() {
    super.initState();
    _selectedStatusFilter = widget.initialFilter ?? 'All';
    Future.microtask(() {
      if (mounted) {
        context.read<StrayViewModel>().fetchStrays(includeAll: true);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<StrayViewModel>();

    List<StrayReport> displayReports = vm.reports;
    if (_selectedStatusFilter != 'All') {
      displayReports = displayReports.where((r) {
        if (_selectedStatusFilter == 'Active') return r.isReported || r.isClaimed;
        if (_selectedStatusFilter == 'Critical') return r.isCritical;
        if (_selectedStatusFilter == 'Claimed') return r.isClaimed;
        if (_selectedStatusFilter == 'Rescued') return r.isRescued || r.isListedForAdoption;
        if (_selectedStatusFilter == 'Dismissed') return r.isDismissed;
        return true;
      }).toList();
    }
    if (_searchQuery.isNotEmpty) {
      displayReports = displayReports.where((r) {
        final species = r.species.toLowerCase();
        final breed = (r.detectedBreed ?? '').toLowerCase();
        final loc = (r.locationLabel ?? '').toLowerCase();
        final id = r.id.toString();
        return species.contains(_searchQuery) ||
            breed.contains(_searchQuery) ||
            loc.contains(_searchQuery) ||
            id.contains(_searchQuery);
      }).toList();
    }

    return Scaffold(
      backgroundColor: AdminTheme.bgCream,
      body: Column(
        children: [
          AdminHeader(
            title: 'Stray Rescue & Triage Monitor',
            centerTitle: true,
            onBack: () => Navigator.of(context).pop(),
            onRefresh: () => vm.fetchStrays(includeAll: true),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AdminTheme.espressoDark,
              onRefresh: () => vm.fetchStrays(includeAll: true),
              child: Column(
                children: [
                  // Top Summary Metric Pills
                  _buildMetricPills(vm),

                  // Search Bar
                  AdminSearchBar(
                    controller: _searchController,
                    onChanged: (val) =>
                        setState(() => _searchQuery = val.trim().toLowerCase()),
                    onClear: () => setState(() => _searchQuery = ''),
                    hintText: 'Search by species, breed, or location...',
                  ),

                  // Status Filter Tabs
                  AdminFilterChips(
                    options: const [
                      'All',
                      'Active',
                      'Critical',
                      'Claimed',
                      'Rescued',
                      'Dismissed',
                    ],
                    selected: _selectedStatusFilter,
                    onSelected: (val) =>
                        setState(() => _selectedStatusFilter = val),
                  ),
                  const SizedBox(height: 6),

                  // Reports List
                  Expanded(
                    child: vm.isLoading
                        ? const Center(
                            child: PetMatchLoader(
                                message: 'Loading stray monitoring feed...'))
                        : displayReports.isEmpty
                            ? const Center(
                                child: Text(
                                  'No stray alerts found under this category.',
                                  style: TextStyle(color: Colors.black54),
                                ),
                              )
                            : ListView.builder(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 4, 16, 24),
                                itemCount: displayReports.length,
                                itemBuilder: (ctx, i) =>
                                    _buildAdminStrayCard(displayReports[i], vm),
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

  Widget _buildMetricPills(StrayViewModel vm) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          _metricPill('Active', vm.activeCount.toString(), Colors.blue.shade700),
          const SizedBox(width: 8),
          _metricPill('Critical', vm.criticalCount.toString(), Colors.red.shade700),
          const SizedBox(width: 8),
          _metricPill('Claimed', vm.claimedCount.toString(), Colors.amber.shade800),
          const SizedBox(width: 8),
          _metricPill('Rescued', vm.rescuedCount.toString(), Colors.green.shade700),
        ],
      ),
    );
  }

  Widget _metricPill(String title, String count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: AdminTheme.cardSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Column(
          children: [
            Text(
              count,
              style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminStrayCard(StrayReport report, StrayViewModel vm) {
    final bool hasProof = report.rescueProofUrl != null && report.rescueProofUrl!.isNotEmpty;

    return AdminCard(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => StrayReportDetailScreen(report: report),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Species & Breed + Status/Severity
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '${report.species} ${report.detectedBreed != null ? '• ${report.detectedBreed}' : ''} (#${report.id})',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: espresso),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusPill(report),
            ],
          ),
            const SizedBox(height: 8),

            // Photos Row (Initial photo + Rescue proof photo if rescued)
            Row(
              children: [
                // Initial Report Photo
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Report Photo', style: TextStyle(fontSize: 10, color: Colors.black54)),
                    const SizedBox(height: 2),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 80,
                        height: 80,
                        color: Colors.grey.shade200,
                        child: (report.photoUrl != null && report.photoUrl!.isNotEmpty)
                            ? AppNetworkImage(imageUrl: report.photoUrl!, fit: BoxFit.cover)
                            : const Icon(Icons.pets, size: 36, color: Colors.grey),
                      ),
                    ),
                  ],
                ),
                if (hasProof) ...[
                  const SizedBox(width: 12),
                  // Rescue Proof Photo
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Rescue Proof Photo', style: TextStyle(fontSize: 10, color: Colors.green, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 80,
                          height: 80,
                          color: Colors.green.shade50,
                          child: AppNetworkImage(imageUrl: report.rescueProofUrl!, fit: BoxFit.cover),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(width: 12),

                // Location & Cluster Count
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.location_on, size: 14, color: Colors.red),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              report.locationLabel ?? 'Lahore',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '(${report.latitude.toStringAsFixed(4)}, ${report.longitude.toStringAsFixed(4)})',
                        style: const TextStyle(fontSize: 11, color: Colors.black54),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: report.reportCount > 1 ? Colors.amber.shade100 : Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Sightings: ${report.reportCount} reports',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: report.reportCount > 1 ? Colors.amber.shade900 : Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Description
            if (report.description != null && report.description!.isNotEmpty) ...[
              Text(
                'Description: ${report.description}',
                style: const TextStyle(fontSize: 12, color: Colors.black87),
              ),
              const SizedBox(height: 6),
            ],

            // User Info
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Reporter: ${report.reporterEmail}', style: const TextStyle(fontSize: 11)),
                  Text(
                    'Rescuer: ${report.claimedByName ?? report.claimedByEmail ?? 'Not Claimed'}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: report.claimedByEmail != null ? Colors.blue.shade800 : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Admin Action Buttons: Force Close / Resolved & Dismiss Fake
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.green.shade800,
                        side: BorderSide(color: Colors.green.shade800),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.check_circle_outline, size: 16),
                      label: const Text(
                        'Force Close / Resolved',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: report.isRescued
                          ? null
                          : () => _handleAdminClose(report, vm),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade800,
                        side: BorderSide(color: Colors.red.shade800),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label: const Text(
                        'Dismiss Fake',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: report.isDismissed
                          ? null
                          : () => _handleDismissFake(report, vm),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
    );
  }

  Widget _buildStatusPill(StrayReport report) {
    Color bg;
    Color fg;
    String text = report.status;

    if (report.isRescued || report.isListedForAdoption) {
      bg = Colors.green.shade100;
      fg = Colors.green.shade900;
      text = report.isListedForAdoption ? 'Listed for Adoption' : 'Rescued';
    } else if (report.isDismissed) {
      bg = Colors.grey.shade300;
      fg = Colors.grey.shade800;
    } else if (report.isClaimed) {
      bg = Colors.blue.shade100;
      fg = Colors.blue.shade900;
    } else if (report.isCritical) {
      bg = Colors.red.shade100;
      fg = Colors.red.shade900;
    } else {
      bg = Colors.orange.shade100;
      fg = Colors.orange.shade900;
    }

    return AdminStatusBadge(
      label: text,
      foregroundColor: fg,
      backgroundColor: bg,
    );
  }

  Future<void> _handleAdminClose(StrayReport report, StrayViewModel vm) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Force Close / Resolve Alert?'),
        content: Text('Are you sure you want to mark report #${report.id} (${report.species}) as Rescued/Resolved?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.green.shade800),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm Resolved'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await vm.adminClose(report.id);
        if (mounted) {
          messenger.showSnackBar(
            const SnackBar(content: Text('Stray alert marked as Resolved!'), backgroundColor: Colors.green),
          );
        }
      } catch (e) {
        locator<IDialogService>().showCustomPetDialog('Action failed: $e');
      }
    }
  }

  Future<void> _handleDismissFake(StrayReport report, StrayViewModel vm) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dismiss Fake / Spam Report?'),
        content: Text('Are you sure you want to dismiss report #${report.id} as fake or spam? It will be removed from the public radar.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade800),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Dismiss Report'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await vm.dismissReport(report.id);
        if (mounted) {
          messenger.showSnackBar(
            const SnackBar(content: Text('Report dismissed as spam/fake.'), backgroundColor: Colors.red),
          );
        }
      } catch (e) {
        locator<IDialogService>().showCustomPetDialog('Action failed: $e');
      }
    }
  }
}
