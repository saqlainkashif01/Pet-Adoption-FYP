import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/admin_ui.dart';
import 'package:petadoption/custom_widgets/stateful_wrapper.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/viewModel/admin_view_models/user_admin_view_model.dart';
import 'package:provider/provider.dart';

class UserAdmin extends StatelessWidget {
  UserAdmin({super.key});

  static const List<String> _roleFilters = [
    'All',
    'Adopter',
    'Donor',
    'NGO',
    'Admin',
  ];

  final scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController searchController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<UserAdminViewModel>();

    return StatefulWrapper(
      onInit: () => viewModel.getUsers(),
      onDispose: () {},
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: AdminTheme.bgCream,
        body: Column(
          children: [
            AdminHeader(
              title: "User Management",
              onBack: viewModel.gotoPrevious,
              onRefresh: viewModel.getUsers,
            ),
            AdminSearchBar(
              controller: searchController,
              onChanged: viewModel.filterUsers,
              onClear: viewModel.resetFilter,
              hintText: "Search by Email",
            ),
            AdminFilterChips(
              options: _roleFilters,
              selected: viewModel.selectedRoleFilter,
              onSelected: viewModel.setRoleFilter,
            ),
            const SizedBox(height: 4),
            Expanded(
              child: viewModel.filteredUsers == null
                  ? const Center(child: Text("No users loaded."))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: viewModel.filteredUsers!.length,
                      itemBuilder: (context, index) {
                        final user = viewModel.filteredUsers![index];
                        return _buildUserCard(context, user, viewModel);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserCard(
      BuildContext context, User user, UserAdminViewModel viewModel) {
    final roleRaw = (user.role ?? "N/A").trim();
    final roleLabel = roleRaw.isEmpty ? "N/A" : roleRaw.toUpperCase();
    final roleIcon = viewModel.getRoleIcon(roleRaw.isEmpty ? "Adopter" : roleRaw);
    final secondaryText = _secondaryLine(user);

    return AdminCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _buildLeadingAvatar(user, roleIcon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.email ?? "N/A",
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
                  secondaryText,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AdminTheme.textMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    AdminStatusBadge(
                      label: roleLabel,
                      icon: roleIcon,
                    ),
                    AdopterTrackRecordBadge(
                      trustTier: user.trustTier ??
                          (user.isLessTrusted ? 'less_trusted_7d' : null),
                      completedAdoptionsCount: user.completedAdoptionsCount,
                      maxOverdueDays: user.maxOverdueDays,
                    ),
                  ],
                ),
                if (user.isLessTrusted && viewModel.isAdmin()) ...[
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () => _confirmRestoreTrusted(context, user, viewModel),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE7F6EC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: const Color(0xFF1B7F3A)
                                .withValues(alpha: 0.4)),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified_user_outlined,
                              size: 13, color: Color(0xFF1B7F3A)),
                          SizedBox(width: 4),
                          Text(
                            'Restore Trusted',
                            style: TextStyle(
                              color: Color(0xFF1B7F3A),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AdminSquareIconButton.edit(
                onTap: () => viewModel.gotoEditUser(user),
              ),
              const SizedBox(width: 8),
              AdminSquareIconButton.delete(
                onTap: () => viewModel.deleteUser(user.userId),
              ),
              const SizedBox(width: 8),
              AdminSquareIconButton.role(
                icon: Icons.link_rounded,
                tooltip: 'Link',
                onTap: () => viewModel.showLink(
                  user.userId,
                  role: user.role ?? "N/A",
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLeadingAvatar(User user, IconData fallbackIcon) {
    final imageUrl = user.profileImage?.trim();
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          imageUrl,
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _iconBox(fallbackIcon),
        ),
      );
    }
    return _iconBox(fallbackIcon);
  }

  Widget _iconBox(IconData icon) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AdminTheme.espressoDark.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AdminTheme.cardBorder, width: 1),
      ),
      child: Icon(icon, color: AdminTheme.espressoDark, size: 20),
    );
  }

  String _secondaryLine(User user) {
    final name = user.name?.trim();
    if (name != null && name.isNotEmpty) return name;
    final phone = user.phoneNumber?.trim();
    if (phone != null && phone.isNotEmpty) return phone;
    return 'ID: ${user.userId}';
  }

  Future<void> _confirmRestoreTrusted(
      BuildContext context, User user, UserAdminViewModel viewModel) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AdminTheme.cardSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Restore Trusted Status',
          style: TextStyle(
            color: AdminTheme.espressoDark,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        content: Text(
          'Restore Trusted status for ${user.name ?? user.email ?? "this user"} and lift their adoption restriction?',
          style: const TextStyle(color: AdminTheme.textPrimary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel',
                style: TextStyle(color: AdminTheme.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1B7F3A),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Restore Trusted'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await viewModel.restoreTrustedStatus(user);
    }
  }
}
