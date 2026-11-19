import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../custom_widgets/app_back_button.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../custom_widgets/pet_match_loader.dart';
import '../../helpers/locator.dart';
import '../../models/response_models/stray_report.dart';
import '../../services/dialog_service.dart';
import '../../viewModel/stray_view_model.dart';

class AdminStrayMonitorScreen extends StatefulWidget {
  const AdminStrayMonitorScreen({super.key});

  @override
  State<AdminStrayMonitorScreen> createState() => _AdminStrayMonitorScreenState();
}

class _AdminStrayMonitorScreenState extends State<AdminStrayMonitorScreen> {
  String _selectedStatusFilter = 'All';

  static const Color espresso = Color(0xFF3D1B00);

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        context.read<StrayViewModel>().fetchStrays(includeAll: true);
      }
    });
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

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: espresso,
        leading: const AppBackButton(color: Colors.white),
        title: const Text(
          'Stray Rescue & Triage Monitor',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Monitor',
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () => vm.fetchStrays(includeAll: true),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => vm.fetchStrays(includeAll: true),
        child: Column(
          children: [
            // Top Summary Metric Pills
            _buildMetricPills(vm),

            // Status Filter Tabs
            _buildFilterTabs(),

            // Reports List
            Expanded(
              child: vm.isLoading
                  ? const Center(child: PetMatchLoader(message: 'Loading stray monitoring feed...'))
                  : displayReports.isEmpty
                      ? const Center(
                          child: Text(
                            'No stray alerts found under this category.',
                            style: TextStyle(color: Colors.black54),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.only(left: 12, right: 12, top: 8, bottom: 24),
                          itemCount: displayReports.length,
                          itemBuilder: (ctx, i) => _buildAdminStrayCard(displayReports[i], vm),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricPills(StrayViewModel vm) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.4)),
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

  Widget _buildFilterTabs() {
    final filters = ['All', 'Active', 'Critical', 'Claimed', 'Rescued', 'Dismissed'];
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.only(left: 12, right: 12, bottom: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: filters.map((filter) {
            final isSelected = _selectedStatusFilter == filter;
            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(
                  filter,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    color: isSelected ? Colors.white : Colors.black87,
                  ),
                ),
                selected: isSelected,
                selectedColor: espresso,
                backgroundColor: Colors.grey.shade200,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => _selectedStatusFilter = filter),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildAdminStrayCard(StrayReport report, StrayViewModel vm) {
    final bool hasProof = report.rescueProofUrl != null && report.rescueProofUrl!.isNotEmpty;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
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
                  ),
                ),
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
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.green.shade800,
                      side: BorderSide(color: Colors.green.shade800),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.check_circle_outline, size: 16),
                    label: const Text('Force Close / Resolved', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    onPressed: report.isRescued
                        ? null
                        : () => _handleAdminClose(report, vm),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade800,
                      side: BorderSide(color: Colors.red.shade800),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('Dismiss Fake', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    onPressed: report.isDismissed
                        ? null
                        : () => _handleDismissFake(report, vm),
                  ),
                ),
              ],
            ),
          ],
        ),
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

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.bold, fontSize: 11)),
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
