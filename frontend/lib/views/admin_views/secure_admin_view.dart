import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/admin_ui.dart';
import 'package:petadoption/custom_widgets/stateful_wrapper.dart';
import 'package:petadoption/helpers/date_formatter.dart';
import 'package:petadoption/models/response_models/secure_meetup.dart';
import 'package:petadoption/viewModel/admin_view_models/secureMeetup_admin_view_model.dart';
import 'package:provider/provider.dart';

class SecureAdminView extends StatefulWidget {
  const SecureAdminView({super.key});

  @override
  State<SecureAdminView> createState() => _SecureAdminViewState();
}

class _SecureAdminViewState extends State<SecureAdminView> {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController searchController = TextEditingController();
  String _selectedStatus = 'All';

  final Color darkBrown = const Color(0xFF3E2723);
  final Color mediumBrown = const Color(0xFF5D4037);
  final Color lightBrown = const Color(0xFFD7CCC8);
  final Color greyTone = Colors.grey.shade400;
  final Color whiteTone = Colors.white;

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  List<SecureMeetup>? _applyStatusFilter(List<SecureMeetup>? items) {
    if (items == null) return null;
    if (_selectedStatus == 'All') return items;
    return items.where((s) {
      final a = (s.approval ?? '').trim().toLowerCase();
      if (_selectedStatus == 'Pending') return a == 'pending';
      if (_selectedStatus == 'Approved') {
        return a == 'valid' || a == 'approved';
      }
      if (_selectedStatus == 'Rejected') {
        return a == 'invalid' || a == 'rejected';
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<SecureMeetupAdminViewModel>();
    final displayed = _applyStatusFilter(viewModel.filteredSecure);

    return StatefulWrapper(
      onInit: () => viewModel.getSecureMeetups(),
      onDispose: () {},
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: AdminTheme.bgCream,
        body: Column(
          children: [
            AdminHeader(
              title: 'Secure Meetups',
              onBack: () => viewModel.gotoPrevious(),
              onRefresh: () => viewModel.getSecureMeetups(),
            ),
            AdminSearchBar(
              controller: searchController,
              onChanged: viewModel.filterSecureMeetup,
              onClear: viewModel.resetFilter,
              hintText: 'Search by Name...',
            ),
            AdminFilterChips(
              options: const ['All', 'Pending', 'Approved', 'Rejected'],
              selected: _selectedStatus,
              onSelected: (val) => setState(() => _selectedStatus = val),
            ),

            // List Section
            Expanded(
              child: displayed == null
                  ? Center(
                      child: Text(
                        "No meetups loaded.",
                        style: TextStyle(
                            color: mediumBrown, fontWeight: FontWeight.w600),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: displayed.length,
                      itemBuilder: (context, index) {
                        final secure = displayed[index];
                        return _buildUserCard(context, secure, viewModel);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserCard(BuildContext context, SecureMeetup secure,
      SecureMeetupAdminViewModel viewModel) {
    Color color = viewModel.getColor(secure.approval ?? "");

    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Address
          Text(
            secure.currentAddress ?? "Unknown Address",
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AdminTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),

          // Time
          Row(
            children: [
              Icon(Icons.access_time, size: 17, color: Colors.grey.shade600),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  formatMeetupDateTime(secure.time, fallback: "--:--"),
                  style: TextStyle(color: mediumBrown, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),

          // Phone
          Row(
            children: [
              Icon(Icons.phone, size: 17, color: Colors.grey.shade600),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  secure.phoneNumber ?? "No phone number",
                  style: TextStyle(color: mediumBrown, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Status & Actions
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: AdminStatusBadge(
                  label: secure.approval ?? "Unknown",
                  foregroundColor: color,
                  backgroundColor: color.withValues(alpha: 0.12),
                ),
              ),
              const SizedBox(width: 8),
              Row(
                children: [
                  AdminSquareIconButton.edit(
                    tooltip: 'Edit',
                    onTap: () => viewModel.gotoEditSecure(secure),
                  ),
                  const SizedBox(width: 8),
                  AdminSquareIconButton.delete(
                    tooltip: 'Delete',
                    onTap: () => viewModel
                        .deleteSecureMeetup(secure.secureMeetupId ?? ""),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
