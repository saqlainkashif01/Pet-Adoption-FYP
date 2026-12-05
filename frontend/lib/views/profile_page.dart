// ignore_for_file: deprecated_member_use

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:petadoption/custom_widgets/app_back_button.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:petadoption/custom_widgets/pet_match_loader.dart';
import 'package:petadoption/helpers/identity_verification_helper.dart';
import 'package:petadoption/helpers/local_image.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/profile_view_model.dart';
import 'package:provider/provider.dart';

import '../helpers/constants.dart';

late ProfileViewModel viewModel;

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final Color primaryColor = const Color(0xFF3E2723);
  final Color accentColor = const Color.fromARGB(255, 83, 36, 6);
  final Color backgroundColor = const Color(0xFFFAF3E0);

  late TextEditingController nameController;
  late TextEditingController phoneController;
  late TextEditingController addressController;

  @override
  void initState() {
    super.initState();

    nameController = TextEditingController();
    phoneController = TextEditingController();
    addressController = TextEditingController();
    viewModel = context.read<ProfileViewModel>();
    // Call API from ViewModel
    Future.microtask(() {
      viewModel.getUser();
    });
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ProfileViewModel>(
      builder: (context, viewModel, _) {
        final profile = viewModel.userProfile;
        final user = viewModel.user;

        // 🔥 Loading state handled by ViewModel
        if (profile == null || user == null) {
          return Scaffold(
            backgroundColor: backgroundColor,
            body: const Center(
              child: PetMatchLoader(message: 'Loading profile...'),
            ),
          );
        }

        // ✅ Fill controllers once
        if (nameController.text.isEmpty) {
          nameController.text = profile.name;
          addressController.text = profile.location;
          phoneController.text = user.phoneNumber ?? "";
        }

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          ),
          child: Scaffold(
            backgroundColor: backgroundColor,
            body: SafeArea(
              bottom: false,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 96),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        gradient: appBarGradient,
                        borderRadius: const BorderRadius.only(
                          bottomLeft: Radius.circular(30),
                          bottomRight: Radius.circular(30),
                        ),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (Navigator.canPop(context))
                            Positioned(
                              left: 8,
                              child: AppBackButton(
                                color: Colors.white,
                                onPressed: () => Navigator.pop(context),
                              ),
                            ),
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 56.0),
                            child: Text(
                              _formatProfileTitle(viewModel.userRole),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _profileHeaderWidget(),
                          _updateInfoWidget(),
                          const SizedBox(height: 16),
                          _infoSectionWidget(),
                          const SizedBox(height: 16),
                        ],
                      ),
                    )
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatProfileTitle(String role) {
    final trimmed = role.trim();
    if (trimmed.isEmpty) return 'Profile';
    if (trimmed.toLowerCase() == 'ngo') return 'NGO Profile';
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1)} Profile';
  }

  Widget _profileHeaderWidget() {
    return Consumer<ProfileViewModel>(
      builder: (_, viewModel, __) {
        User? user = viewModel.user;
        final profile = viewModel.userProfile;

        if (user == null) {
          return const Center(child: Text("User data is unavailable"));
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Stack(
              alignment: Alignment.bottomRight,
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 15,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 38,
                    backgroundColor: accentColor.withValues(alpha: 0.1),
                    backgroundImage: viewModel.path != null
                        ? localImageProvider(viewModel.path ?? "")
                        : (user.profileImage != null &&
                                user.profileImage!.isNotEmpty)
                            ? NetworkImage(user.profileImage!)
                                as ImageProvider
                            : const AssetImage('assets/images/noprofile.png'),
                  ),
                ),
                if (viewModel.editMode)
                  InkWell(
                    onTap: () {
                      if (viewModel.path != null) {
                        viewModel.removeImagePath();
                      } else {
                        viewModel.saveImagePath();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.grey.shade300),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                      child: viewModel.path != null
                          ? Icon(Icons.delete, size: 22, color: primaryColor)
                          : Icon(Icons.camera_alt,
                              size: 22, color: primaryColor),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile?.name ?? "Name not set",
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: primaryColor,
                      letterSpacing: 0.3,
                    ),
                  ),
                  if (user.email != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        "@${(user.email ?? "N/A").split("@")[0]}",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 34,
              child: OutlinedButton.icon(
                onPressed: () => viewModel.seteditMode(!viewModel.editMode),
                icon: Icon(
                  viewModel.editMode ? Icons.edit_off_rounded : Icons.edit,
                  size: 14,
                  color: viewModel.editMode
                      ? Colors.white
                      : Colors.brown.shade800,
                ),
                label: Text(
                  viewModel.editMode ? "Cancel" : "Edit",
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: viewModel.editMode
                        ? Colors.white
                        : Colors.brown.shade800,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  backgroundColor: viewModel.editMode
                      ? Colors.brown.shade600
                      : Colors.white,
                  side: BorderSide(
                    color: viewModel.editMode
                        ? Colors.brown.shade600
                        : Colors.brown.shade300,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _updateInfoWidget() {
    return Consumer<ProfileViewModel>(
      builder: (_, viewModel, __) {
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: viewModel.editMode
              ? Padding(
                  key: const ValueKey('update_button_wrap'),
                  padding: const EdgeInsets.only(top: 12),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: InkWell(
                      key: const ValueKey('update_button'),
                      onTap: () async {
                        await viewModel.updateUser(
                          phoneController.text,
                          addressController.text,
                          nameController.text,
                        );
                        viewModel.seteditMode(false);
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 9, horizontal: 24),
                        decoration: BoxDecoration(
                          color: Colors.brown.shade700,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  Colors.brown.shade900.withValues(alpha: 0.35),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Text(
                          "Update",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        );
      },
    );
  }

  Future<void> _handleModeSwitch(ProfileViewModel vm) async {
    if (vm.switchingMode) return;
    if (vm.isAdopterMode) {
      await vm.switchToDonorMode();
    } else {
      await vm.switchToAdopterMode();
    }
    if (mounted) {
      setState(() {});
    }
  }

  Widget _modeSwitchCard(ProfileViewModel viewModel) {
    final adopterMode = viewModel.isAdopterMode;
    final modeTitle = adopterMode ? "Adopter Mode" : "Donor Mode";
    final subtitle = adopterMode
        ? "Discovering matched pets and submitting adoption requests."
        : "Listing and managing pets as a donor.";
    final buttonText =
        adopterMode ? "Switch to Donor Mode" : "Switch to Adopter Mode";

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDF9F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF8C5828).withValues(alpha: 0.25),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8C5828).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header Row
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFF7A441E).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.pets,
                  size: 20,
                  color: Color(0xFF5C3419),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  modeTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF5C3419),
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF5C3419),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  "ACTIVE",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Subtitle
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 13,
              color: const Color(0xFF7A441E).withValues(alpha: 0.85),
              height: 1.3,
            ),
          ),
          const SizedBox(height: 14),
          // Full-Width Action Button
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton.icon(
              onPressed: viewModel.switchingMode
                  ? null
                  : () => _handleModeSwitch(viewModel),
              icon: viewModel.switchingMode
                  ? const SizedBox.shrink()
                  : const Icon(
                      Icons.swap_horiz_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
              label: viewModel.switchingMode
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CupertinoActivityIndicator(
                        radius: 8,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      buttonText,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF5C3419),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoSectionWidget() {
    return Consumer<ProfileViewModel>(
      builder: (_, viewModel, __) {
        User? user = viewModel.user;
        final profile = viewModel.userProfile;

        if (user == null) {
          return const Center(child: Text("User data is unavailable"));
        }

        final roleLower = viewModel.userRole.toLowerCase();
        final isAdopter = roleLower == 'adopter';
        final isNgo = roleLower == 'ngo' ||
            (user.orgName != null && user.orgName!.trim().isNotEmpty);

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (viewModel.canSwitchMode) _modeSwitchCard(viewModel),
            _buildExpandableCard(
              icon: Icons.person,
              title: "Personal Information",
              children: [
                viewModel.editMode
                    ? _editableField("Name", nameController, Icons.person)
                    : _infoTile("Name", profile?.name ?? "-"),
                _infoTile("Email", user.email ?? "N/A"),
                viewModel.editMode
                    ? _editableField(
                        "Phone", phoneController, Icons.phone_callback)
                    : _infoTile("Phone", user.phoneNumber ?? "N/A"),
                viewModel.editMode
                    ? _editableField(
                        "Address", addressController, Icons.location_on)
                    : _infoTile("Address", profile?.location ?? "-"),
              ],
            ),
            _buildExpandableCard(
              icon: Icons.security,
              title: "Login and Security",
              children: [
                _infoTile("Role", viewModel.userRole),
                _infoTile("Device ID", user.deviceId ?? "N/A"),
                _infoTile(
                  "Is Active",
                  (profile?.isActive ?? false) ? "Yes" : "No",
                  color:
                      (profile?.isActive ?? false) ? Colors.green : Colors.red,
                ),
              ],
            ),
            if (['donor', 'adopter', 'ngo'].contains(roleLower))
              _buildActionCard(
                icon: Icons.verified_user_outlined,
                title: isNgo
                    ? "Identity / NGO Verification"
                    : "Identity Verification",
                status: IdentityVerificationHelper.formatStatusLabel(
                    viewModel.unifiedVerificationStatus),
                statusColor: IdentityVerificationHelper.getStatusColor(
                    viewModel.unifiedVerificationStatus),
                onTap: viewModel.gotoOwnVerification,
              ),
            if (isAdopter && !isNgo)
              _buildActionCard(
                icon: Icons.psychology_outlined,
                title: "Lifestyle & Matching Preferences",
                status: "3-Step Matching",
                statusColor: const Color(0xFFFF9B04),
                onTap: () {
                  locator<NavigationService>().pushNamed(
                    Routes.questionnaire,
                    data: null,
                    args: TransitionType.slideRight,
                  );
                },
              ),
            _buildActionCard(
              icon: Icons.logout_rounded,
              title: "Logout",
              onTap: () => _handleLogout(context, viewModel),
            ),
          ],
        );
      },
    );
  }

  Future<void> _handleLogout(
      BuildContext context, ProfileViewModel viewModel) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Logout"),
        content: const Text("Are you sure you want to log out of PetMatch?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5D1F00),
              foregroundColor: Colors.white,
            ),
            child: const Text("Logout"),
          ),
        ],
      ),
    );
    if (confirm == true) {
      viewModel.logout();
    }
  }

  Widget _editableField(
      String label, TextEditingController controller, IconData? icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: DefaultTextInput(
        icon: icon,
        controller: controller,
        hintText: label,
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    String? status,
    Color? statusColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 6,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          splashColor: accentColor.withValues(alpha: 0.1),
          highlightColor: accentColor.withValues(alpha: 0.05),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(icon, color: accentColor, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                      fontSize: 14.5,
                      letterSpacing: 0.15,
                    ),
                  ),
                ),
                if (status != null) ...[
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 130),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: (statusColor ?? accentColor)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: (statusColor ?? accentColor)
                              .withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: statusColor ?? accentColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Icon(
                  Icons.chevron_right,
                  color: accentColor.withValues(alpha: 0.7),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExpandableCard({
    required String title,
    required List<Widget> children,
    IconData? icon, // optional icon parameter
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor: Colors.transparent,
            splashColor: accentColor.withValues(alpha: 0.1),
            highlightColor: accentColor.withValues(alpha: 0.05),
            unselectedWidgetColor: accentColor,
          ),
          child: ExpansionTile(
            tilePadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            childrenPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            iconColor: accentColor,
            collapsedIconColor: accentColor.withValues(alpha: 0.7),
            title: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, color: accentColor, size: 22),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                      fontSize: 14.5,
                      letterSpacing: 0.15,
                    ),
                  ),
                ),
              ],
            ),
            children: children,
          ),
        ),
      ),
    );
  }

  Widget _infoTile(String label, String value, {Color? color}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label,
          style: const TextStyle(
              fontSize: 14, color: Colors.grey, fontWeight: FontWeight.w600)),
      subtitle: Text(
        value,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: color ?? primaryColor,
        ),
      ),
    );
  }
}
