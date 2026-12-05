import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/admin_ui.dart';
import 'package:petadoption/custom_widgets/stateful_wrapper.dart';
import 'package:petadoption/models/response_models/user_profile.dart';
import 'package:petadoption/viewModel/admin_view_models/adopter_admin_view_model.dart';
import 'package:provider/provider.dart';

class AdopterAdmin extends StatelessWidget {
  AdopterAdmin({super.key});

  final scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController searchController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AdopterAdminViewModel>();

    return StatefulWrapper(
      onInit: () => viewModel.getAdopters(),
      onDispose: () {},
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: AdminTheme.bgCream,
        body: Column(
          children: [
            AdminHeader(
              title: "Manage Adopters",
              onBack: viewModel.gotoPrevious,
              onRefresh: viewModel.getAdopters,
            ),
            AdminSearchBar(
              controller: searchController,
              onChanged: viewModel.filterAdopters,
              onClear: viewModel.resetFilter,
              hintText: "Search by Name",
            ),
            Expanded(
              child: viewModel.filteredAdopters == null
                  ? const Center(child: Text("No adopters loaded."))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: viewModel.filteredAdopters!.length,
                      itemBuilder: (context, index) {
                        final user = viewModel.filteredAdopters![index];
                        return _buildUserCard(user, viewModel);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserCard(UserProfile user, AdopterAdminViewModel viewModel) {
    final isLive = user.isActive.toString() == 'true';
    final displayText = isLive ? "Live" : "Offline";
    final locationText =
        user.location.trim().isNotEmpty ? user.location : 'No location';

    return AdminCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AdminTheme.espressoDark.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AdminTheme.cardBorder, width: 1),
            ),
            child: const Icon(
              Icons.person_rounded,
              color: AdminTheme.espressoDark,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AdminTheme.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  locationText,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AdminTheme.textMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                AdminStatusBadge(
                  label: displayText,
                  foregroundColor: isLive ? null : Colors.red.shade700,
                  backgroundColor: isLive ? null : const Color(0xFFFEE2E2),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AdminSquareIconButton.edit(
                onTap: () => viewModel.gotoEditAdopter(user),
              ),
              const SizedBox(width: 8),
              AdminSquareIconButton.delete(
                onTap: () => viewModel.deleteAdopter(user.adopterId ?? ""),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
