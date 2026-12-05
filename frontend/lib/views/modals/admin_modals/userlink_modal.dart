// ignore_for_file: must_be_immutable

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:petadoption/custom_widgets/admin_ui.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:petadoption/viewModel/admin_view_models/user_admin_view_model.dart';
import 'package:provider/provider.dart';
import '../../../models/hive_models/user.dart';
import '../../../models/response_models/pet_response.dart';
import '../../../models/response_models/user_profile.dart';

class UserLinkModal extends StatelessWidget {
  final UserProfile? userProfile;
  final List<PetResponse>? pets;
  final User user;

  const UserLinkModal({
    super.key,
    this.userProfile,
    required this.user,
    this.pets,
  });

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<UserAdminViewModel>();
    final effectiveProfile = viewModel.userProfile ?? userProfile;
    final effectivePets = viewModel.pets ?? pets;
    final isChecking = viewModel.isCheckingLinks;
    final hasError = viewModel.linkCheckError != null;
    final canEdit = viewModel.isAdmin();

    final displayName = (effectiveProfile?.name ?? '').trim().isNotEmpty
        ? effectiveProfile!.name.trim()
        : (user.email ?? 'User');
    final displayEmail = (user.email ?? 'No email').trim();
    final roleLabel = (user.role ?? 'User').trim().toUpperCase();
    final isActive = effectiveProfile?.isActive == true;
    final statusLabel = effectiveProfile == null
        ? (isChecking ? 'Checking' : 'Unknown')
        : (isActive ? 'Live' : 'Inactive');

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            decoration: BoxDecoration(
              color: AdminTheme.bgCream,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AdminTheme.espressoDark.withValues(alpha: 0.18),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Material(
                color: AdminTheme.bgCream,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildHeader(context),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildProfileSummaryCard(
                              displayName: displayName,
                              displayEmail: displayEmail,
                              roleLabel: roleLabel,
                              statusLabel: statusLabel,
                              isActive: isActive,
                              hasProfile: effectiveProfile != null,
                            ),
                            _buildDetailsCard(
                              context: context,
                              profile: effectiveProfile,
                              isChecking: isChecking,
                              hasError: hasError,
                              petCount: effectivePets?.length ?? 0,
                            ),
                            if (effectivePets != null &&
                                effectivePets.isNotEmpty)
                              _buildLinkedPetsSection(effectivePets),
                            const SizedBox(height: 6),
                            _buildFooterActions(
                              context: context,
                              canEdit: canEdit,
                              viewModel: viewModel,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        gradient: AdminTheme.headerGradient,
      ),
      child: Row(
        children: [
          const Icon(
            Icons.badge_rounded,
            color: Colors.white,
            size: 22,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'User Information',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Material(
            color: Colors.white,
            shape: const CircleBorder(),
            child: InkWell(
              onTap: () => Navigator.of(context).pop(),
              customBorder: const CircleBorder(),
              child: const SizedBox(
                width: 30,
                height: 30,
                child: Icon(
                  Icons.close_rounded,
                  color: AdminTheme.espressoDark,
                  size: 18,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileSummaryCard({
    required String displayName,
    required String displayEmail,
    required String roleLabel,
    required String statusLabel,
    required bool isActive,
    required bool hasProfile,
  }) {
    return AdminCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AdminTheme.espressoDark.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AdminTheme.cardBorder, width: 1),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: (user.profileImage != null &&
                      user.profileImage!.isNotEmpty)
                  ? AppNetworkImage(
                      imageUrl: user.profileImage!,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => const Icon(
                        Icons.person_rounded,
                        color: AdminTheme.espressoDark,
                        size: 26,
                      ),
                    )
                  : const Icon(
                      Icons.person_rounded,
                      color: AdminTheme.espressoDark,
                      size: 26,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: const TextStyle(
                    color: AdminTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  displayEmail,
                  style: const TextStyle(
                    color: AdminTheme.textMuted,
                    fontSize: 13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    AdminStatusBadge(label: roleLabel),
                    AdminStatusBadge(
                      label: statusLabel,
                      foregroundColor: !hasProfile
                          ? AdminTheme.textMuted
                          : (isActive
                              ? const Color(0xFF1B7F3A)
                              : const Color(0xFFB91C1C)),
                      backgroundColor: !hasProfile
                          ? AdminTheme.bgCream
                          : (isActive
                              ? const Color(0xFFE7F6EC)
                              : const Color(0xFFFEE2E2)),
                    ),
                    AdopterTrackRecordBadge(
                      trustTier: user.trustTier ??
                          (user.isLessTrusted ? 'less_trusted_7d' : null),
                      completedAdoptionsCount: user.completedAdoptionsCount,
                      maxOverdueDays: user.maxOverdueDays,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsCard({
    required BuildContext context,
    required UserProfile? profile,
    required bool isChecking,
    required bool hasError,
    required int petCount,
  }) {
    final location = (profile?.location ?? '').trim().isNotEmpty
        ? profile!.location.trim()
        : 'Not provided';
    final phone = (user.phoneNumber ?? '').trim().isNotEmpty
        ? user.phoneNumber!.trim()
        : 'Not provided';
    final deviceId = (user.deviceId ?? '').trim().isNotEmpty
        ? user.deviceId!.trim()
        : 'Not available';

    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildKeyValueRow('Location', location),
          const Divider(color: AdminTheme.cardBorder, height: 18, thickness: 1),
          _buildKeyValueRow('Phone Number', phone),
          if (user.trustTier != null && user.trustTier != 'unverified') ...[
            const Divider(color: AdminTheme.cardBorder, height: 18, thickness: 1),
            _buildKeyValueRow(
              'Track Record',
              '${user.completedAdoptionsCount} Adopted • ${user.onTimeCheckinsCount} Check-Ins'
              '${user.maxOverdueDays > 0 ? ' • ${user.maxOverdueDays}d Overdue' : ''}',
            ),
          ],
          const Divider(color: AdminTheme.cardBorder, height: 18, thickness: 1),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                'Device ID',
                style: TextStyle(
                  color: AdminTheme.textMuted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: SelectableText(
                    deviceId,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      color: AdminTheme.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              if (deviceId != 'Not available') ...[
                const SizedBox(width: 6),
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: deviceId));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Device ID copied'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.copy_rounded,
                      size: 16,
                      color: AdminTheme.espressoDark,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const Divider(color: AdminTheme.cardBorder, height: 18, thickness: 1),
          Row(
            children: [
              const Text(
                'Linked Records',
                style: TextStyle(
                  color: AdminTheme.textMuted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _buildLinkedStatusPill(
                    isChecking: isChecking,
                    hasError: hasError,
                    petCount: petCount,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKeyValueRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AdminTheme.textMuted,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: AdminTheme.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLinkedStatusPill({
    required bool isChecking,
    required bool hasError,
    required int petCount,
  }) {
    if (isChecking) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFFB45309).withValues(alpha: 0.35),
          ),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 12,
              height: 12,
              child: CupertinoActivityIndicator(radius: 6),
            ),
            SizedBox(width: 6),
            Flexible(
              child: Text(
                'Checking linked records...',
                style: TextStyle(
                  color: Color(0xFFB45309),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    if (hasError) {
      return const AdminStatusBadge(
        label: 'Link check unavailable',
        foregroundColor: Color(0xFFB45309),
        backgroundColor: Color(0xFFFEF3C7),
        icon: Icons.info_outline_rounded,
      );
    }

    return AdminStatusBadge(
      label: petCount > 0
          ? 'Linked records verified ($petCount)'
          : 'Linked records verified',
      foregroundColor: const Color(0xFF1B7F3A),
      backgroundColor: const Color(0xFFE7F6EC),
      icon: Icons.check_circle_rounded,
    );
  }

  Widget _buildLinkedPetsSection(List<PetResponse> petList) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 4, bottom: 8),
          child: Text(
            'Linked Pets',
            style: TextStyle(
              color: AdminTheme.espressoDark,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        for (final pet in petList)
          AdminCard(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: (pet.image != null && pet.image!.isNotEmpty)
                      ? AppNetworkImage(
                          imageUrl: pet.image!,
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => const Icon(
                            Icons.pets_rounded,
                            color: AdminTheme.espressoDark,
                            size: 24,
                          ),
                        )
                      : Container(
                          width: 44,
                          height: 44,
                          color: AdminTheme.espressoDark.withValues(alpha: 0.08),
                          child: const Icon(
                            Icons.pets_rounded,
                            color: AdminTheme.espressoDark,
                            size: 22,
                          ),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pet.name ?? 'Unnamed Pet',
                        style: const TextStyle(
                          color: AdminTheme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${pet.animal ?? "Unknown"} • ${pet.breed ?? "Unknown"}',
                        style: const TextStyle(
                          color: AdminTheme.textMuted,
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AdminStatusBadge(
                  label: (pet.isApproved ?? 'Pending'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildFooterActions({
    required BuildContext context,
    required bool canEdit,
    required UserAdminViewModel viewModel,
  }) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 40,
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: AdminTheme.espressoDark,
                side: const BorderSide(color: AdminTheme.cardBorder, width: 1.2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Close',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
        if (canEdit) ...[
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 40,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  viewModel.gotoEditUser(user);
                },
                icon: const Icon(Icons.edit_rounded, size: 16),
                label: const Text(
                  'Edit User',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AdminTheme.espressoDark,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
