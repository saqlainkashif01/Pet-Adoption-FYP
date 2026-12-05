// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/admin_ui.dart';
import 'package:petadoption/custom_widgets/stateful_wrapper.dart';
import 'package:provider/provider.dart';

import '../../models/response_models/health_info.dart';
import '../../viewModel/admin_view_models/health_admin_view_model.dart';

class HealthAdmin extends StatelessWidget {
  HealthAdmin({super.key});

  final scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController searchController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<HealthAdminViewModel>();

    return StatefulWrapper(
      onInit: () => viewModel.gethealthInfo(),
      onDispose: () {},
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: AdminTheme.bgCream,
        body: Column(
          children: [
            AdminHeader(
              title: 'HealthInfo Management',
              onBack: () => viewModel.gotoPrevious(),
              onRefresh: viewModel.gethealthInfo,
            ),
            AdminSearchBar(
              controller: searchController,
              onChanged: viewModel.filterHealths,
              onClear: viewModel.resetFilter,
              hintText: 'Search by Name...',
            ),
            Expanded(
              child: viewModel.loadError != null
                  ? Center(child: Text(viewModel.loadError!))
                  : viewModel.filteredInfo == null
                      ? const Center(child: Text("No healths loaded."))
                      : viewModel.filteredInfo!.isEmpty
                          ? const Center(
                              child: Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Text(
                                      'No pet health records yet. Donors must save pet health details first. Configure vaccination, disease and disability options under General Management.')))
                          : ListView.builder(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 4, 16, 16),
                              itemCount: viewModel.filteredInfo!.length,
                              itemBuilder: (context, index) {
                                final health = viewModel.filteredInfo![index];
                                return _buildHealthCard(
                                    context, health, viewModel);
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHealthCard(BuildContext context, PetHealthInfo health,
      HealthAdminViewModel viewModel) {
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Pet Name & Animal Type
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  "${health.petName} (${health.animalName})",
                  style: const TextStyle(
                    color: AdminTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              AdminStatusBadge(
                label: health.animalName ?? "N/A",
                foregroundColor: AdminTheme.amberAccent,
                backgroundColor: AdminTheme.amberAccent.withValues(alpha: 0.12),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Disease Info
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.medical_services,
                  size: 20, color: AdminTheme.textMuted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  health.diseaseName ?? "No Disease Info",
                  style: const TextStyle(
                    color: AdminTheme.textPrimary,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),

          // Optional Disability
          if ((health.disabilityName ?? "").isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.accessibility,
                    size: 20, color: AdminTheme.textMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    health.disabilityName!,
                    style: const TextStyle(
                      color: AdminTheme.espressoDark,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 14),

          // Action Buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AdminSquareIconButton.edit(
                tooltip: 'Edit',
                onTap: () async {
                  await viewModel.gotoEdithealth(health);
                },
              ),
              const SizedBox(width: 8),
              AdminSquareIconButton.delete(
                tooltip: 'Delete',
                onTap: () {
                  viewModel.deleteHealth(health.healthId ?? "", health.petId);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
