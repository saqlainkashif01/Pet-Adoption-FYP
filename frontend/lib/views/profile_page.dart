import 'package:petadoption/viewModel/favourite_viewmodel.dart';
// ignore_for_file: deprecated_member_use

import 'package:petadoption/helpers/identity_verification_helper.dart';
import 'package:petadoption/helpers/local_image.dart';

import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:petadoption/custom_widgets/mode_switch_prompt.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:petadoption/custom_widgets/loading_indicators.dart';
import 'package:petadoption/helpers/colors.dart';
import 'package:petadoption/helpers/current_location.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/models/response_models/secure_meetup.dart';
import 'package:petadoption/viewModel/profile_view_model.dart';
import 'package:provider/provider.dart';

import '../helpers/constants.dart';
import '../helpers/date_formatter.dart';
import '../services/dialog_service.dart';
import '../services/global_service.dart';

IDialogService get _dialogService => locator<IDialogService>();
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
              child: FadingCircularDots(
                count: 8,
                radius: 20,
                dotRadius: 3,
                duration: Duration(milliseconds: 1200),
              ),
            ),
          );
        }

        // ✅ Fill controllers once
        if (nameController.text.isEmpty) {
          nameController.text = profile.name;
          addressController.text = profile.location;
          phoneController.text = user.phoneNumber ?? "";
        }

        return Scaffold(
          backgroundColor: backgroundColor,
          body: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    decoration: BoxDecoration(
                      gradient: appBarGradient,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(30),
                        bottomRight: Radius.circular(30),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        '${viewModel.userRole} Profile',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 5, horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _profileHeaderWidget(),
                        const SizedBox(height: 24),
                        _updateInfoWidget(),
                        const SizedBox(height: 24),
                        _infoSectionWidget(),
                        const SizedBox(height: 24),
                      ],
                    ),
                  )
                ],
              ),
            ),
          ),
        );
      },
    );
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
            // Profile image & name
            Row(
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
                                : const AssetImage(
                                    'assets/images/noprofile.png'),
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
                              ? Icon(Icons.delete,
                                  size: 22, color: primaryColor)
                              : Icon(Icons.camera_alt,
                                  size: 22, color: primaryColor),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile?.name ?? "Name not set",
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                        letterSpacing: 0.4,
                      ),
                    ),
                    if (user.email != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          "@${(user.email ?? "N/A").split("@")[0]}",
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),

            const Spacer(),

            // Logout button on the right
            IconButton(
              icon: Icon(Icons.login_outlined, color: darkbrown),
              onPressed: () {
                viewModel.logout();
              },
              tooltip: "Logout",
            ),
          ],
        );
      },
    );
  }

  Widget _updateInfoWidget() {
    return Consumer<ProfileViewModel>(
      builder: (_, viewModel, __) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            ChoiceChip(
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Edit",
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      letterSpacing: 0.8,
                      color: viewModel.editMode
                          ? Colors.white
                          : Colors.brown.shade800,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    viewModel.editMode ? Icons.edit_off_rounded : Icons.edit,
                    size: 12,
                    color: viewModel.editMode
                        ? Colors.white
                        : Colors.brown.shade800,
                  ),
                ],
              ),
              selected: viewModel.editMode,
              selectedColor: Colors.brown.shade600,
              backgroundColor: const Color.fromARGB(255, 255, 255, 255),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              elevation: viewModel.editMode ? 5 : 0,
              pressElevation: 8,
              onSelected: (selected) {
                viewModel.seteditMode(selected);
              },
              labelPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: viewModel.editMode
                  ? InkWell(
                      key: const ValueKey('update_button'),
                      onTap: () async {
                        await viewModel.updateUser(
                          phoneController.text,
                          addressController.text,
                          nameController.text,
                        );
                        viewModel.seteditMode(false);
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        margin: const EdgeInsets.only(left: 12),
                        padding: const EdgeInsets.symmetric(
                            vertical: 10, horizontal: 28),
                        decoration: BoxDecoration(
                          color: Colors.brown.shade700,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  Colors.brown.shade900.withValues(alpha: 0.5),
                              blurRadius: 12,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: const Text(
                          "Update",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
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
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFDF9F2),
        borderRadius: BorderRadius.circular(18),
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
                  style: const TextStyle(
                    fontSize: 16,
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
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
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
    final savedPets =
        context.watch<FavouriteViewmodel>().favourites ?? viewModel.favorites;
    return Consumer<ProfileViewModel>(
      builder: (_, viewModel, __) {
        User? user = viewModel.user;
        final profile = viewModel.userProfile;

        if (user == null) {
          return const Center(child: Text("User data is unavailable"));
        }

        return Column(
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
            if (['donor', 'adopter', 'ngo']
                .contains(viewModel.userRole.toLowerCase())) ...[
              _buildActionCard(
                icon: Icons.verified_user_outlined,
                title: "Identity Verification",
                status: IdentityVerificationHelper.formatStatusLabel(
                    viewModel.unifiedVerificationStatus),
                statusColor: IdentityVerificationHelper.getStatusColor(
                    viewModel.unifiedVerificationStatus),
                onTap: viewModel.gotoOwnVerification,
              ),
              _buildActionCard(
                icon: Icons.payments_outlined,
                title: "Payment Requests",
                onTap: viewModel.gotoPaymentInbox,
              ),
              if (['donor', 'ngo']
                  .contains(viewModel.userRole.toLowerCase())) ...[
                _buildActionCard(
                  icon: Icons.pets,
                  title: "My Listed Pets",
                  onTap: viewModel.gotoMyPets,
                ),
                _buildActionCard(
                  icon: Icons.add_circle_outline,
                  title: "Donate / Add Pet",
                  onTap: viewModel.gotoAddPet,
                ),
              ],
              if (['adopter', 'ngo'].contains(viewModel.userRole.toLowerCase()))
                _buildActionCard(
                  icon: Icons.health_and_safety_outlined,
                  title: "Post-Adoption Check-Ins",
                  status: "Milestones",
                  statusColor: const Color(0xFFFF9B04),
                  onTap: viewModel.gotoPostAdoptionCheckups,
                ),
              if (['donor', 'admin', 'ngo']
                      .contains(viewModel.userRole.toLowerCase()) ||
                  (user.orgName != null && user.orgName!.isNotEmpty))
                _buildActionCard(
                  icon: Icons.monitor_heart_outlined,
                  title: "Post-Adoption Welfare Monitor",
                  status: "Surveillance",
                  statusColor: const Color(0xFF388E3C),
                  onTap: viewModel.gotoWelfareMonitor,
                ),
            ],
            if (['adopter', 'ngo'].contains(viewModel.userRole.toLowerCase()) &&
                savedPets != null &&
                savedPets.isNotEmpty)
              _buildExpandableCard(
                icon: Icons.favorite,
                title: "Saved Pets (View Only)",
                children: savedPets
                    .where((f) => f.pet != null)
                    .map((f) => _buildPetCard(f.pet!))
                    .toList(),
              ),
            if (viewModel.meets != null && viewModel.meets!.isNotEmpty)
              _buildExpandableCard(
                icon: Icons.handshake,
                title: viewModel.userRole.toLowerCase() == "donor"
                    ? "Handover Schedule"
                    : "Meetups",
                children: viewModel.meets!
                    .map((meet) => _buildMeetupCard(meet))
                    .toList(),
              ),
            if (viewModel.securemeets.isNotEmpty)
              _buildExpandableCard(
                icon: Icons.lock,
                title: "Secure Meetup",
                children: viewModel.securemeets
                    .map((secure) => _buildSecureMeetupCard(secure))
                    .toList(),
              ),
          ],
        );
      },
    );
  }

  Widget _buildMeetupCard(Meetup meet) {
    final bool isThreeStepProtected =
        (meet.addVerification ?? "").toLowerCase() == "applied";

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color.fromARGB(255, 255, 244, 236),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.15),
            blurRadius: 6,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Icon for Meetup
          InkWell(
            onTap: () {
              viewModel.gotoMeetupModal(meet);
            },
            child: CircleAvatar(
              radius: 30,
              backgroundColor: Colors.blue.shade100,
              child: Icon(Icons.handshake, size: 40, color: Colors.blueAccent),
            ),
          ),
          const SizedBox(width: 16),

          // Meetup Info
          Expanded(
            child: Column(
              spacing: 5,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Pet Name + Lock Icon if protected
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(100),
                              color: const Color.fromARGB(255, 254, 170, 3),
                            ),
                            child: const Icon(Icons.pets_sharp),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            meet.petName ?? "Unknown Pet",
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF3E2723),
                            ),
                          ),
                          if (meet.isCompleted) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.purple.shade50,
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: Colors.purple.shade300),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check_circle,
                                      size: 13, color: Colors.purple),
                                  SizedBox(width: 4),
                                  Text(
                                    'Adopted',
                                    style: TextStyle(
                                      color: Colors.purple,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (isThreeStepProtected)
                      const Tooltip(
                        message: "3 Step Protected",
                        child: Icon(
                          Icons.lock,
                          color: Colors.orange,
                          size: 20,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),

                _infoLine("Location", meet.location),
                _infoLine("Time", formatMeetupDateTime(meet.time)),
                _infoLine("Adopter", meet.adopterEmail),
                _infoLine("Donor", meet.donorEmail),

                if (meet.rejectionReason != null &&
                    meet.rejectionReason!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      "Rejected: ${meet.rejectionReason}",
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                const SizedBox(height: 10),

                // ---------- Application & Payment Status ----------

// Usage in your column
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildAdminVerification(meet),
                    if (meet.application != null)
                      _buildApplicationStatus(meet)
                    else if (['adopter', 'ngo']
                        .contains(viewModel.userRole.toLowerCase()))
                      _buildStatusChip(
                          label: 'Submit application',
                          description: 'Request a review instead of paying',
                          icon: Icons.description_outlined,
                          color: Colors.brown,
                          onTap: () => viewModel.gotoApplication(meet)),
                    const SizedBox(height: 10),
                    _buildPaymentStatus(meet),
                    const SizedBox(height: 10),
                    _buildVerificationStatus(meet),
                    if (meet.isCompleted) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.purple.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.purple.shade300),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.verified,
                                color: Colors.purple, size: 18),
                            const SizedBox(width: 6),
                            Text(
                              'Adoption Completed - Pet Adopted',
                              style: TextStyle(
                                color: Colors.purple.shade700,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (viewModel.userRole.toLowerCase() == 'donor' ||
                        viewModel.userRole.toLowerCase() == 'ngo' ||
                        viewModel.userRole.toLowerCase() == 'admin' ||
                        meet.donorId ==
                            locator<GlobalService>().getuser()?.userId ||
                        meet.userId ==
                            locator<GlobalService>().getuser()?.userId) ...[
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: meet.meetupId == null
                            ? null
                            : () async {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Complete Handover'),
                                    content: Text(
                                      'Mark adoption as complete for "${meet.petName ?? "this pet"}"? This will officially mark the pet as Adopted.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, false),
                                        child: const Text('Cancel'),
                                      ),
                                      ElevatedButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, true),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.purple,
                                          foregroundColor: Colors.white,
                                        ),
                                        child: const Text('Confirm'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm == true && meet.meetupId != null) {
                                  await viewModel
                                      .completeMeetup(meet.meetupId!);
                                }
                              },
                        icon: const Icon(Icons.check_circle_outline,
                            size: 18, color: Colors.white),
                        label: const Text(
                          'Mark as Adopted / Complete Handover',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.purple.shade700,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ],
                )
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _resolveSecureMeetupLocation(SecureMeetup secureMeetup) {
    final info = secureMeetup.meetupinfo;
    final candidates = [
      info?.location,
      info?.locationName,
      info?.address,
      secureMeetup.location,
      secureMeetup.locationName,
      secureMeetup.address,
      secureMeetup.currentAddress,
    ];

    for (final candidate in candidates) {
      final trimmed = candidate?.trim();
      if (trimmed != null &&
          trimmed.isNotEmpty &&
          trimmed != 'Not known' &&
          trimmed != 'null' &&
          !trimmed.startsWith('Not Supported')) {
        return trimmed;
      }
    }

    final lat = (info?.latitude ?? secureMeetup.latitude)?.trim();
    final lng = (info?.longitude ?? secureMeetup.longitude)?.trim();
    if (lat != null && lat.isNotEmpty && lng != null && lng.isNotEmpty) {
      return '$lat, $lng';
    }

    return 'Location not specified';
  }

  Widget _buildSecureMeetupCard(SecureMeetup secureMeetup) {
    final info = secureMeetup.meetupinfo;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color.fromARGB(255, 255, 244, 236),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.15),
            blurRadius: 6,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        spacing: 5,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---------- PET NAME ----------
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(100),
                  color: const Color.fromARGB(255, 254, 170, 3),
                ),
                child: const Icon(Icons.pets_sharp),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  info?.petName ?? "Unknown Pet",
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF3E2723),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // ---------- TIME ----------
          _iconText(Icons.timelapse_rounded,
              formatMeetupDateTime(info?.time ?? secureMeetup.time)),

          // ---------- LOCATION ----------
          Builder(
            builder: (context) {
              final saved = _resolveSecureMeetupLocation(secureMeetup);
              final lat = (info?.latitude ?? secureMeetup.latitude)?.trim();
              final lng = (info?.longitude ?? secureMeetup.longitude)?.trim();

              final isCoords =
                  lat != null && lng != null && saved == '$lat, $lng';

              if (!isCoords && saved != 'Location not specified') {
                return _iconText(Icons.location_on, saved);
              }

              if (lat != null &&
                  lat.isNotEmpty &&
                  lng != null &&
                  lng.isNotEmpty) {
                return FutureBuilder<String>(
                  future:
                      CurrentLocation().getAddressFromLatLngString(lat, lng),
                  builder: (context, snapshot) {
                    final data = snapshot.data?.trim();
                    if (data != null &&
                        data.isNotEmpty &&
                        data != 'Not known' &&
                        !data.startsWith('Not Supported')) {
                      return _iconText(Icons.location_on, data);
                    }
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return _iconText(
                          Icons.location_on, 'Loading location...');
                    }
                    return _iconText(Icons.location_on, saved);
                  },
                );
              }

              return _iconText(Icons.location_on, saved);
            },
          ),

          // ---------- ADOPTER ----------
          Row(
            children: [
              Expanded(
                  child: _iconText(Icons.person, info?.adopterEmail ?? "")),
              InkWell(
                onTap: () {
                  // Protection link action
                },
                child: Tooltip(
                  message: "Protection Link",
                  child: Icon(
                    Icons.security,
                    color: Colors.green.shade600,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),

          // ---------- DONOR ----------
          _iconText(Icons.volunteer_activism, info?.donorEmail ?? ""),

          // ---------- STATUS BADGE ----------
          if (secureMeetup.approval != null &&
              secureMeetup.approval!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: (secureMeetup.approval?.toLowerCase() == "valid" ||
                        secureMeetup.approval?.toLowerCase() == "approved")
                    ? Colors.green.shade50
                    : (secureMeetup.approval?.toLowerCase() == "invalid" ||
                            secureMeetup.approval?.toLowerCase() == "rejected")
                        ? Colors.red.shade50
                        : Colors.orange.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: (secureMeetup.approval?.toLowerCase() == "valid" ||
                          secureMeetup.approval?.toLowerCase() == "approved")
                      ? Colors.green.shade300
                      : (secureMeetup.approval?.toLowerCase() == "invalid" ||
                              secureMeetup.approval?.toLowerCase() ==
                                  "rejected")
                          ? Colors.red.shade300
                          : Colors.orange.shade300,
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    (secureMeetup.approval?.toLowerCase() == "valid" ||
                            secureMeetup.approval?.toLowerCase() == "approved")
                        ? Icons.verified
                        : (secureMeetup.approval?.toLowerCase() == "invalid" ||
                                secureMeetup.approval?.toLowerCase() ==
                                    "rejected")
                            ? Icons.cancel
                            : Icons.hourglass_top_rounded,
                    size: 16,
                    color: (secureMeetup.approval?.toLowerCase() == "valid" ||
                            secureMeetup.approval?.toLowerCase() == "approved")
                        ? Colors.green.shade800
                        : (secureMeetup.approval?.toLowerCase() == "invalid" ||
                                secureMeetup.approval?.toLowerCase() ==
                                    "rejected")
                            ? Colors.red.shade800
                            : Colors.orange.shade800,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    "Status: ${secureMeetup.approval}",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: (secureMeetup.approval?.toLowerCase() == "valid" ||
                              secureMeetup.approval?.toLowerCase() ==
                                  "approved")
                          ? Colors.green.shade800
                          : (secureMeetup.approval?.toLowerCase() ==
                                      "invalid" ||
                                  secureMeetup.approval?.toLowerCase() ==
                                      "rejected")
                              ? Colors.red.shade800
                              : Colors.orange.shade800,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (secureMeetup.rejectionReason != null &&
              secureMeetup.rejectionReason!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              "Rejection Reason: ${secureMeetup.rejectionReason}",
              style: TextStyle(
                fontSize: 12,
                color: Colors.red.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],

          const SizedBox(height: 14),

          // ---------- START MEETUP BUTTON ----------
          if (secureMeetup.meetupinfo?.isCompleted == true)
            Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.purple.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.purple.shade300),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.verified, color: Colors.purple, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Handover Completed & Pet Adopted',
                      style: TextStyle(
                        color: Colors.purple,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            Center(
              child: ElevatedButton.icon(
                onPressed: () {
                  viewModel.gotoEditSecure(secureMeetup);
                },
                icon: const Icon(Icons.handshake, size: 24),
                label: const Text(
                  'Start Meetup',
                  style: TextStyle(fontSize: 18),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color.fromARGB(255, 53, 30, 14),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 6,
                  shadowColor: Colors.brown.shade200,
                ),
              ),
            ),
            if (secureMeetup.meetupId != null &&
                (viewModel.userRole.toLowerCase() == 'donor' ||
                    viewModel.userRole.toLowerCase() == 'ngo' ||
                    viewModel.userRole.toLowerCase() == 'admin')) ...[
              const SizedBox(height: 8),
              Center(
                child: TextButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Complete Handover'),
                        content: Text(
                          'Mark adoption as complete for "${info?.petName ?? "this pet"}"? This will officially mark the pet as Adopted.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.purple,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Confirm'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true && secureMeetup.meetupId != null) {
                      await viewModel.completeMeetup(secureMeetup.meetupId!);
                    }
                  },
                  icon: const Icon(Icons.check_circle_outline,
                      size: 16, color: Colors.purple),
                  label: const Text(
                    'Mark as Adopted / Complete Handover',
                    style: TextStyle(
                      color: Colors.purple,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _iconText(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF3E2723), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 15,
                color: Color(0xFF3E2723),
              ),
            ),
          ),
        ],
      ),
    );
  }

// ----------------- Widgets for Status -----------------
  Widget _buildStatusChip({
    Function()? onTap,
    required String label,
    required IconData icon,
    required Color color,
    String? description,
    IconData? descriptionIcon,
    Color? descriptionIconColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChoiceChip(
          label: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          selected: true,
          onSelected: (_) => onTap?.call(), // ✅ Actually call the function
          selectedColor: color,
          backgroundColor: color.withValues(alpha: 0.6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(5),
          ),
        ),
        if (description != null && description.isNotEmpty) ...[
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                descriptionIcon ?? Icons.info_outline,
                color: descriptionIconColor ?? Colors.orange,
                size: 16,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  description,
                  style: TextStyle(
                    fontSize: 13,
                    color: descriptionIconColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildApplicationStatus(Meetup meetup) {
    final status = (meetup.application?.verificationStatus ?? "").toLowerCase();

    if (status == "rejected") {
      return _buildStatusChip(
        onTap: () {
          viewModel.gotoApplication(meetup);
        },
        label: "Rejected",
        description: "Correct your application and resubmit for review",
        descriptionIcon: Icons.warning,
        descriptionIconColor: Colors.red,
        icon: Icons.warning,
        color: Colors.red,
      );
    } else if (status == "pending") {
      return _buildStatusChip(
        onTap: () {
          viewModel.gotoApplication(meetup);
        },
        label: "Pending",
        icon: Icons.hourglass_empty,
        color: Colors.grey,
      );
    } else if (status == "approved") {
      return _buildStatusChip(
        onTap: () {
          viewModel.gotoApplication(meetup);
        },
        label: "Approved",
        icon: Icons.note_alt_sharp,
        color: Colors.amber,
      );
    }

    return const SizedBox.shrink();
  }

  bool _isPaymentVerified(Meetup meet) {
    final status =
        (meet.verificationmeetup?.paymentStatus ?? meet.paymentStatus ?? "")
            .trim()
            .toLowerCase();
    if (["paid", "approved", "verified"].contains(status)) {
      return true;
    }
    final reqStatus = (meet.paymentRequestStatus ?? "").trim().toLowerCase();
    if (["paid", "approved", "verified"].contains(reqStatus)) {
      return true;
    }
    if (meet.paymentInfo?.paymentId != null &&
        meet.paymentInfo!.paymentId!.isNotEmpty) {
      return true;
    }
    return false;
  }

  Widget _buildVerificationStatus(Meetup meet) {
    final status = (meet.userVerification?.verificationStatus ??
            meet.verificationmeetup?.adopterVerificationStatus ??
            meet.adopterVerificationStatus ??
            "")
        .trim()
        .toLowerCase();

    if (["approved", "done", "valid", "verified"].contains(status)) {
      return _buildStatusChip(
        onTap: () {
          viewModel.gotoVerifyPage(meet);
        },
        label: "Verified",
        icon: Icons.security,
        color: Colors.green,
      );
    }

    if (status == "pending") {
      return _buildStatusChip(
        onTap: () {
          viewModel.gotoVerifyPage(meet);
        },
        label: "Pending",
        icon: Icons.hourglass_top,
        color: Colors.amber,
      );
    }

    if (status == "rejected" || status == "invalid") {
      return _buildStatusChip(
        onTap: () {
          viewModel.gotoVerifyPage(meet);
        },
        label: "Rejected",
        icon: Icons.error_outline,
        color: Colors.red,
      );
    }

    return _buildStatusChip(
      onTap: () {
        if (_isPaymentVerified(meet) ||
            (meet.application != null &&
                meet.application?.verificationStatus.toString().toLowerCase() ==
                    "approved")) {
          viewModel.gotoVerifyPage(meet);
        } else {
          _dialogService.showBeautifulToast("Please Pay Payment To Verify");
        }
      },
      label: "Not Verified",
      icon: Icons.security_update_warning_sharp,
      color: Colors.red,
    );
  }

  Widget _buildPaymentStatus(Meetup meetup) {
    if (_isPaymentVerified(meetup)) {
      return _buildStatusChip(
        onTap: () {
          viewModel.gotoPaymentPage(meetup);
        },
        label: "Payment Verified",
        icon: Icons.verified,
        color: Colors.green,
      );
    }
    return _buildStatusChip(
      onTap: () {
        viewModel.gotoPaymentPage(meetup);
      },
      label: "Payment request / transfer",
      icon: Icons.payment,
      color: Colors.red,
    );
  }

  Widget _buildAdminVerification(Meetup meetup) {
    if (meetup.verificationmeetup?.adopterVerificationStatus != null) {
      switch (meetup.verificationmeetup?.adopterVerificationStatus
          .toString()
          .toLowerCase()) {
        case "pending":
          return _buildStatusChip(
            label:
                "Admin ${meetup.verificationmeetup?.adopterVerificationStatus.toString()}",
            description: "Secure Meetup Will Start After Approved",
            icon: Icons.admin_panel_settings_outlined,
            color: Colors.grey,
          );
        case "rejected":
          return _buildStatusChip(
            label:
                "Admin ${meetup.verificationmeetup?.adopterVerificationStatus.toString()}",
            description: "Admin rejected verification",
            icon: Icons.add_moderator_outlined,
            color: Colors.red,
          );
        case "approved":
          return _buildStatusChip(
            label:
                "Admin ${meetup.verificationmeetup?.adopterVerificationStatus.toString()}",
            description: "Admin approved — Secure Meetup is active.",
            icon: Icons.admin_panel_settings_rounded,
            color: Colors.green,
          );
      }
    }
    return SizedBox();
  }

  Widget _buildPetCard(PetResponse pet) {
    final isApproved = pet.isApprovedClean;
    final isRejected = pet.isRejectedClean;
    final isLive = pet.isLive ?? false;
    final isAdopted = pet.isAdoptedClean;

    final Color statusColor =
        isApproved ? Colors.green : (isRejected ? Colors.red : Colors.orange);

    final String liveBadgeText;
    final Color liveBadgeColor;
    if (isAdopted) {
      liveBadgeText = 'Adopted';
      liveBadgeColor = Colors.purple;
    } else if (isApproved) {
      liveBadgeText = isLive ? 'Live' : 'Not published';
      liveBadgeColor = isLive ? Colors.green : Colors.blueGrey;
    } else if (isRejected) {
      liveBadgeText = 'Needs changes';
      liveBadgeColor = Colors.red;
    } else {
      liveBadgeText = 'Awaiting approval';
      liveBadgeColor = Colors.orange;
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.15),
            blurRadius: 6,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Rounded Image
          ClipRRect(
            borderRadius: BorderRadius.circular(50),
            child: pet.image != null && pet.image!.isNotEmpty
                ? AppNetworkImage(
                    imageUrl: pet.image!,
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => SizedBox(
                      width: 80,
                      height: 80,
                      child: Center(
                          child: FadingCircularDots(
                        count: 10,
                        radius: 20,
                        dotRadius: 4,
                        duration: Duration(milliseconds: 1200),
                      )),
                    ),
                    errorWidget: (context, url, error) => Image.asset(
                      'assets/images/nopet.png',
                      width: 80,
                      height: 80,
                      fit: BoxFit.cover,
                    ),
                  )
                : Image.asset(
                    'assets/images/nopet.png',
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                  ),
          ),
          const SizedBox(width: 16),

          // Pet Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Name & Link
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        pet.name ?? "Unnamed",
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF3E2723),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () async {
                        await viewModel.gotopetDetail(pet);
                      },
                      child: const Icon(Icons.link, color: Colors.blueAccent),
                    ),
                  ],
                ),
                if (pet.isShelterListing == true) ...[
                  const SizedBox(height: 4),
                  VerifiedShelterBadge(
                    shelterName: pet.shelterName,
                    compact: true,
                  ),
                ],
                const SizedBox(height: 8),

                // Approval + Live Status Badges
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isApproved
                            ? "Approved"
                            : (isRejected ? "Rejected" : "Pending"),
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: liveBadgeColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        liveBadgeText,
                        style: TextStyle(
                          color: liveBadgeColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                _infoLine("Animal", pet.animal),
                _infoLine("Breed", pet.breed),
                _infoLine("Age", pet.age?.toString()),
                _infoLine("Gender", pet.gender),
                _infoLine("Location", pet.location),
                if (pet.description != null)
                  _infoLine("About", pet.description),
                if (pet.rejectionReason != null &&
                    pet.rejectionReason!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      "Rejected: ${pet.rejectionReason}",
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontWeight: FontWeight.w600,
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

  Widget _infoLine(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: "$label: ",
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.black87,
                fontSize: 15,
              ),
            ),
            TextSpan(
              text: value ?? "N/A",
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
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
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
          borderRadius: BorderRadius.circular(16),
          splashColor: accentColor.withValues(alpha: 0.1),
          highlightColor: accentColor.withValues(alpha: 0.05),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            child: Row(
              children: [
                Icon(icon, color: accentColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                      fontSize: 15,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                if (status != null) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color:
                          (statusColor ?? accentColor).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color:
                            (statusColor ?? accentColor).withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        color: statusColor ?? accentColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Icon(
                  Icons.chevron_right,
                  color: accentColor.withValues(alpha: 0.7),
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
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
        borderRadius: BorderRadius.circular(16),
        child: Theme(
          data: Theme.of(context).copyWith(
            dividerColor: Colors.transparent,
            splashColor: accentColor.withValues(alpha: 0.1),
            highlightColor: accentColor.withValues(alpha: 0.05),
            unselectedWidgetColor: accentColor,
          ),
          child: ExpansionTile(
            tilePadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            childrenPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            iconColor: accentColor,
            collapsedIconColor: accentColor.withValues(alpha: 0.7),
            title: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, color: accentColor),
                  const SizedBox(width: 8),
                ],
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: primaryColor,
                    fontSize: 15,
                    letterSpacing: 0.2,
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
