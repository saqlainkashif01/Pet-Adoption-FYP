import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../custom_widgets/app_back_button.dart';
import '../custom_widgets/app_network_image.dart';
import '../custom_widgets/pet_match_loader.dart';
import '../helpers/identity_verification_helper.dart';
import '../helpers/local_image.dart';
import '../helpers/locator.dart';
import '../models/response_models/meetup.dart';
import '../models/response_models/user_verification.dart';
import '../services/dialog_service.dart';
import '../services/global_service.dart';
import '../viewModel/user_verification_view_model.dart';

class CnicInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.replaceAll(RegExp(r'\D'), '');
    final buffer = StringBuffer();
    for (int i = 0; i < text.length && i < 13; i++) {
      if (i == 5 || i == 12) {
        buffer.write('-');
      }
      buffer.write(text[i]);
    }
    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class UserVerificationPage extends StatefulWidget {
  final Meetup? meetup;
  final String? userId;
  const UserVerificationPage({super.key, this.meetup, this.userId});

  @override
  State<UserVerificationPage> createState() => _UserVerificationPageState();
}

class _UserVerificationPageState extends State<UserVerificationPage> {
  final address = TextEditingController();
  final orgNameController = TextEditingController();
  final fullNameController = TextEditingController();
  final cnicNumberController = TextEditingController();
  bool isRescuer = false;
  bool isEditing = false;

  String? get effectiveUserId {
    if (widget.userId != null) return widget.userId;
    final currentUserId = locator<GlobalService>().getuser()?.userId;
    final isAdmin =
        locator<GlobalService>().getuser()?.role?.toLowerCase() == 'admin';
    if (isAdmin) {
      return widget.meetup?.adopterId ?? widget.meetup?.userId ?? currentUserId;
    }
    return currentUserId;
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      if (!mounted) return;
      final vm = context.read<UserVerificationViewModel>();
      await vm.loadOwn(effectiveUserId);
      if (mounted) {
        address.text = vm.own?.address ?? '';
        final user = locator<GlobalService>().getuser();
        fullNameController.text = user?.name ?? '';
        if (vm.own?.cnicNumber != null && vm.own!.cnicNumber!.isNotEmpty) {
          cnicNumberController.text = vm.own!.cnicNumber!;
        }
        setState(() {
          isRescuer = vm.own?.isRescuer ?? false;
          orgNameController.text = vm.own?.organizationName ?? '';
        });
      }
    });
  }

  @override
  void dispose() {
    address.dispose();
    orgNameController.dispose();
    fullNameController.dispose();
    cnicNumberController.dispose();
    super.dispose();
  }

  String _maskCnic(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '35202-*******-1';
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 5) return '35202-*******-1';
    final prefix = digits.length >= 5 ? digits.substring(0, 5) : '35202';
    final last = digits.isNotEmpty ? digits.substring(digits.length - 1) : '1';
    return '$prefix-*******-$last';
  }

  Widget _buildStatusBanner(String normalizedStatus, String? rejectionReason) {
    Color bgColor;
    Color borderColor;
    Color textColor;
    Color iconColor;
    IconData icon;
    String title;
    String subtitle;
    String badgeText;

    switch (normalizedStatus) {
      case IdentityVerificationHelper.statusVerified:
        bgColor = const Color(0xFFE8F5E9);
        borderColor = const Color(0xFFA5D6A7);
        textColor = const Color(0xFF1B5E20);
        iconColor = const Color(0xFF2E7D32);
        icon = Icons.verified_user_rounded;
        title = 'Identity Verified';
        subtitle =
            'Your CNIC has been approved for pet adoptions, listings, and secure meetups.';
        badgeText = 'Status: Verified';
        break;

      case IdentityVerificationHelper.statusPending:
        bgColor = const Color(0xFFFFF8E1);
        borderColor = const Color(0xFFFFE082);
        textColor = const Color(0xFF92400E);
        iconColor = const Color(0xFFB45309);
        icon = Icons.hourglass_top_rounded;
        title = 'Verification Under Review';
        subtitle = 'Our admin team is reviewing your CNIC submission.';
        badgeText = 'Status: Pending Admin Review';
        break;

      case IdentityVerificationHelper.statusRejected:
        bgColor = const Color(0xFFFFEBEE);
        borderColor = const Color(0xFFFFCDD2);
        textColor = const Color(0xFFB91C1C);
        iconColor = const Color(0xFFC62828);
        icon = Icons.warning_amber_rounded;
        title = 'Verification Needs Attention';
        subtitle = 'Status: Rejected — please update and resend';
        badgeText = 'Action Required';
        break;

      case IdentityVerificationHelper.statusUnverified:
      default:
        bgColor = const Color(0xFFFFF9F0);
        borderColor = const Color(0xFFFFE0B2);
        textColor = const Color(0xFF5D1F00);
        iconColor = const Color(0xFFB45309);
        icon = Icons.shield_outlined;
        title = 'Identity Verification Required';
        subtitle =
            'CNIC verification builds trust for safe animal handovers, prevents fraud, and ensures a secure community for pets, adopters, and donors.';
        badgeText = 'Status: Not submitted';
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.brown.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: borderColor.withOpacity(0.5)),
                ),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: Text(
                            badgeText,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: iconColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: textColor.withOpacity(0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (normalizedStatus == IdentityVerificationHelper.statusRejected &&
              rejectionReason != null &&
              rejectionReason.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline,
                      size: 16, color: Color(0xFFC62828)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Review: $rejectionReason',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFB91C1C),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryCard(UserVerificationViewModel vm) {
    final user = locator<GlobalService>().getuser();
    final displayName = fullNameController.text.trim().isNotEmpty
        ? fullNameController.text.trim()
        : (user?.name ?? 'Verified Identity');

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.brown.shade100, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.lock_rounded, size: 18, color: Color(0xFF5D1F00)),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Submitted CNIC Record',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF5D1F00),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF4E8),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFFFD4A8)),
                ),
                child: const Text(
                  'Encrypted & Locked',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF5D1F00),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildSummaryRow(
            Icons.person_outline_rounded,
            'Full Name',
            displayName,
          ),
          const Divider(height: 18),
          _buildSummaryRow(
            Icons.credit_card_rounded,
            'CNIC Number',
            _maskCnic(cnicNumberController.text),
          ),
          const Divider(height: 18),
          _buildSummaryRow(
            Icons.location_on_outlined,
            'Address',
            vm.own?.address ?? 'Not specified',
          ),
          if (isRescuer || (vm.own?.isRescuer ?? false)) ...[
            const Divider(height: 18),
            _buildSummaryRow(
              Icons.business_outlined,
              'Organization',
              vm.own?.organizationName ?? 'Verified Rescuer',
            ),
          ],
          const Divider(height: 18),
          _buildSummaryRow(
            Icons.calendar_today_rounded,
            'Submission Date',
            'Active Verification Record',
          ),
          const SizedBox(height: 18),
          const Text(
            'Submitted Document Copies',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Color(0xFF5D1F00),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildLockedThumbnail(
                  title: 'CNIC Front Side',
                  tag: 'CNIC front',
                  local: vm.cnicpath,
                  remote: vm.own?.cnicPic,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildLockedThumbnail(
                  title: 'CNIC Back Side',
                  tag: 'CNIC back',
                  local: vm.cnicBackPath,
                  remote: vm.own?.cnicBackPic,
                ),
              ),
            ],
          ),
          if (vm.billImage != null ||
              (vm.own?.proofOfResidence != null &&
                  vm.own!.proofOfResidence!.trim().isNotEmpty)) ...[
            const SizedBox(height: 12),
            _buildLockedThumbnail(
              title: 'Proof of Residence',
              tag: 'Proof of address',
              local: vm.billImage,
              remote: vm.own?.proofOfResidence,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Colors.brown.shade400),
        const SizedBox(width: 10),
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: Colors.brown.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2D1810),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLockedThumbnail({
    required String title,
    required String tag,
    String? local,
    String? remote,
  }) {
    final hasImage =
        local != null || (remote != null && remote.trim().isNotEmpty);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF8F5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.brown.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: Color(0xFF5D1F00),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.lock_rounded, size: 14, color: Colors.grey),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            tag,
            style: TextStyle(
              fontSize: 10,
              color: Colors.brown.shade400,
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              height: 90,
              width: double.infinity,
              child: hasImage
                  ? (local != null
                      ? Image(
                          image: localImageProvider(local),
                          fit: BoxFit.cover,
                        )
                      : AppNetworkImage(imageUrl: remote!, fit: BoxFit.cover))
                  : Container(
                      color: Colors.brown.shade50,
                      child: const Center(
                        child: Icon(Icons.badge_outlined,
                            color: Colors.brown, size: 28),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool enabled = true,
    int maxLength = 100,
    int maxLines = 1,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 12, bottom: 6),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF5D1F00),
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: TextField(
            enabled: enabled,
            controller: controller,
            maxLength: maxLength,
            maxLines: maxLines,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            style: const TextStyle(fontSize: 14, color: Color(0xFF2D1810)),
            decoration: InputDecoration(
              counterText: '',
              hintText: hint,
              hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade400),
              prefixIcon: Icon(icon, color: const Color(0xFF5D1F00), size: 20),
              filled: true,
              fillColor: enabled ? Colors.white : const Color(0xFFF9F6F2),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide(color: Colors.brown.shade100),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide(color: Colors.brown.shade100),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide:
                    const BorderSide(color: Color(0xFF5D1F00), width: 1.5),
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide(color: Colors.brown.shade100),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _buildUploadCard({
    required String title,
    required String testTag,
    required String? local,
    required String? remote,
    required void Function(String) onSelected,
    required bool enabled,
  }) {
    final hasImage =
        local != null || (remote != null && remote.trim().isNotEmpty);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasImage
              ? const Color(0xFF5D1F00).withOpacity(0.3)
              : const Color(0xFFFFE4D1),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.brown.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: enabled
            ? () async {
                final picker = ImagePicker();
                final image = await picker.pickImage(
                  source: ImageSource.camera,
                  maxWidth: 1920,
                  maxHeight: 1080,
                  imageQuality: 85,
                );
                if (image != null && mounted) {
                  onSelected(image.path);
                }
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.badge_outlined,
                        size: 20,
                        color: Color(0xFF5D1F00),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: Color(0xFF5D1F00),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    testTag,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.brown.shade400,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (hasImage) ...[
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 160,
                        width: double.infinity,
                        child: local != null
                            ? Image(
                                image: localImageProvider(local),
                                fit: BoxFit.cover,
                              )
                            : AppNetworkImage(
                                imageUrl: remote!,
                                fit: BoxFit.cover,
                              ),
                      ),
                    ),
                    if (enabled)
                      Positioned(
                        bottom: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF5D1F00),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.edit_outlined,
                                  size: 13, color: Colors.white),
                              SizedBox(width: 4),
                              Text(
                                'Change',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ] else ...[
                Container(
                  height: 130,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFBF8F5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.brown.shade100,
                      style: BorderStyle.solid,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF5D1F00).withOpacity(0.08),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.camera_alt_outlined,
                          size: 28,
                          color: Color(0xFF5D1F00),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap to capture live photo via camera',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.brown.shade800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Camera-only capture required for KYC verification',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.brown.shade400,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitVerification(
      BuildContext context, UserVerificationViewModel vm) async {
    if (vm.submitting) return;

    final addr = address.text.trim();
    if (addr.length < 5) {
      locator<IDialogService>().showCustomPetDialog(
          'Please enter your full address (at least 5 characters).');
      return;
    }
    if (vm.cnicpath == null &&
        (vm.own?.cnicPic == null || vm.own!.cnicPic!.isEmpty)) {
      locator<IDialogService>()
          .showCustomPetDialog('Please upload the front side of your CNIC.');
      return;
    }
    if (vm.cnicBackPath == null &&
        (vm.own?.cnicBackPic == null || vm.own!.cnicBackPic!.isEmpty)) {
      locator<IDialogService>()
          .showCustomPetDialog('Please upload the back side of your CNIC.');
      return;
    }

    final saved = await vm.addUserVerification(
      widget.meetup,
      UserVerification(
        address: addr,
        cnicNumber: cnicNumberController.text.trim().isNotEmpty
            ? cnicNumberController.text.trim()
            : null,
        isRescuer: isRescuer,
        organizationName: orgNameController.text.trim().isNotEmpty
            ? orgNameController.text.trim()
            : null,
      ),
      effectiveUserId,
    );
    if (saved && mounted) {
      setState(() {
        isEditing = false;
      });
      locator<IDialogService>().showCustomPetDialog(
          'Verification submitted successfully. Awaiting administrator review.');
    }
  }

  Future<void> _reviewIdentity(BuildContext context,
      UserVerificationViewModel vm, bool approved) async {
    final controller = TextEditingController();
    final route = DialogRoute<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          approved ? 'Approve this identity?' : 'Reject this identity?',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF5D1F00),
          ),
        ),
        content: approved
            ? const Text(
                'Check both CNIC sides and the submitted address before approving.')
            : TextField(
                controller: controller,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: 'Rejection reason',
                  hintText: 'e.g., CNIC photo blurry or address mismatch',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: approved
                  ? const Color(0xFF2E7D32)
                  : const Color(0xFFC62828),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    final confirmed = await Navigator.of(context).push(route);
    await route.completed;
    final reason = controller.text.trim();
    controller.dispose();
    if (confirmed != true || !mounted) return;
    final success = await vm.reviewVerification(
        vm.own!.verificationId!, approved, reason, effectiveUserId);
    if (success && mounted) {
      locator<IDialogService>().showCustomPetDialog(
        approved
            ? 'Identity approved successfully.'
            : 'Identity rejected.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<UserVerificationViewModel>();
    final isAdmin =
        locator<GlobalService>().getuser()?.role?.toLowerCase() == 'admin';

    if (vm.loadingOwn) {
      return Scaffold(
        backgroundColor: const Color(0xFFFAF6F0),
        appBar: AppBar(
          leading: const AppBackButton(color: Color(0xFF5D1F00)),
          title: const Text(
            'My identity verification',
            style: TextStyle(
              color: Color(0xFF5D1F00),
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          backgroundColor: const Color(0xFFFAF6F0),
          elevation: 0,
          centerTitle: true,
        ),
        body: const Center(
          child:
              PetMatchLoader(message: 'Checking identity verification status...'),
        ),
      );
    }

    final rawStatus = vm.own?.verificationStatus?.trim().toLowerCase();
    final normalizedStatus =
        IdentityVerificationHelper.normalizeStatus(rawStatus);

    final hasSubmission = vm.own != null &&
        (rawStatus == 'pending' ||
            rawStatus == 'approved' ||
            rawStatus == 'verified' ||
            rawStatus == 'rejected');

    final isLocked = (normalizedStatus ==
                IdentityVerificationHelper.statusPending ||
            normalizedStatus == IdentityVerificationHelper.statusVerified) &&
        !isEditing;

    return Scaffold(
      backgroundColor: const Color(0xFFFAF6F0),
      appBar: AppBar(
        leading: const AppBackButton(color: Color(0xFF5D1F00)),
        title: const Text(
          'My identity verification',
          style: TextStyle(
            color: Color(0xFF5D1F00),
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        backgroundColor: const Color(0xFFFAF6F0),
        elevation: 0,
        centerTitle: true,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.brown.shade100),
              ),
              child: Row(
                children: [
                  Icon(Icons.shield_outlined,
                      size: 18, color: Colors.brown.shade600),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Only you and administrators can view these identity documents. Submit your own address and both sides of your CNIC.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.brown.shade700,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _buildStatusBanner(normalizedStatus, vm.own?.rejectionReason),
            if (isLocked) ...[
              _buildSummaryCard(vm),
              if (isEditing)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Center(
                    child: TextButton.icon(
                      onPressed: () => setState(() => isEditing = false),
                      icon: const Icon(Icons.close, size: 16),
                      label: const Text('Cancel Edit'),
                    ),
                  ),
                ),
            ] else ...[
              _buildPillField(
                controller: fullNameController,
                label: 'Full Name as on CNIC',
                hint: 'e.g., Muhammad Ali Khan',
                icon: Icons.person_outline_rounded,
                enabled: !vm.submitting,
              ),
              _buildPillField(
                controller: cnicNumberController,
                label: '13-digit CNIC Number',
                hint: 'XXXXX-XXXXXXX-X',
                icon: Icons.credit_card_rounded,
                keyboardType: TextInputType.number,
                inputFormatters: [CnicInputFormatter()],
                maxLength: 15,
                enabled: !vm.submitting,
              ),
              _buildPillField(
                controller: address,
                label: 'Your full address',
                hint: 'House/Street, Area, City',
                icon: Icons.location_on_outlined,
                maxLength: 500,
                enabled: !vm.submitting,
              ),
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF9F0),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFFFE0B2)),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Register as Verified Rescuer / Animal Shelter',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Color(0xFF5D1F00),
                          ),
                        ),
                        subtitle: const Text(
                          'Grants authority to claim, rescue, and list stray animals for adoption.',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: isRescuer,
                        activeColor: const Color(0xFFFF7700),
                        onChanged: vm.submitting
                            ? null
                            : (val) {
                                setState(() => isRescuer = val);
                              },
                      ),
                      if (isRescuer) ...[
                        const SizedBox(height: 8),
                        _buildPillField(
                          controller: orgNameController,
                          label: 'Shelter / Organization Name (optional)',
                          hint: 'e.g., Lahore Animal Rescue / TWS',
                          icon: Icons.business_outlined,
                          maxLength: 150,
                          enabled: !vm.submitting,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              _buildUploadCard(
                title: 'CNIC Front Side',
                testTag: 'CNIC front',
                local: vm.cnicpath,
                remote: vm.own?.cnicPic,
                onSelected: (p) {
                  vm.cnicpath = p;
                  vm.notifyListeners();
                },
                enabled: !vm.submitting,
              ),
              _buildUploadCard(
                title: 'CNIC Back Side',
                testTag: 'CNIC back',
                local: vm.cnicBackPath,
                remote: vm.own?.cnicBackPic,
                onSelected: (p) {
                  vm.cnicBackPath = p;
                  vm.notifyListeners();
                },
                enabled: !vm.submitting,
              ),
              _buildUploadCard(
                title: 'Proof of Residence (optional)',
                testTag: 'Optional utility bill',
                local: vm.billImage,
                remote: vm.own?.proofOfResidence,
                onSelected: (p) {
                  vm.billImage = p;
                  vm.notifyListeners();
                },
                enabled: !vm.submitting,
              ),
            ],
            if (vm.error != null)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline,
                        color: Color(0xFFB91C1C), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        vm.error!,
                        style: const TextStyle(
                          color: Color(0xFFB91C1C),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                key: const Key('submit_verification_btn'),
                onPressed: vm.submitting
                    ? null
                    : () async {
                        if (isLocked) {
                          setState(() {
                            isEditing = true;
                          });
                          return;
                        }
                        await _submitVerification(context, vm);
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5D1F00),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      const Color(0xFF5D1F00).withOpacity(0.6),
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: vm.submitting
                    ? const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CupertinoActivityIndicator(
                              radius: 9,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Submitting...',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            hasSubmission
                                ? 'Resubmit Verification'
                                : 'Submit for Verification',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          if (hasSubmission)
                            const Text(
                              'Update & Resend Verification',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.white70,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                        ],
                      ),
              ),
            ),
            if (isAdmin && vm.own?.verificationId != null) ...[
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.brown.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.brown.withOpacity(0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.admin_panel_settings_rounded,
                            color: Color(0xFF5D1F00), size: 20),
                        SizedBox(width: 8),
                        Text(
                          'Administrator Review',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Color(0xFF5D1F00),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'As an administrator, you can verify or reject this user\'s identity submission.',
                      style:
                          TextStyle(fontSize: 12, color: Colors.brown.shade600),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF2E7D32),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25),
                                ),
                              ),
                              onPressed: vm.submitting
                                  ? null
                                  : () => _reviewIdentity(context, vm, true),
                              icon: const Icon(Icons.check_circle_outline,
                                  size: 18),
                              label: const Text('Approve'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFC62828),
                                side:
                                    const BorderSide(color: Color(0xFFC62828)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(25),
                                ),
                              ),
                              onPressed: vm.submitting
                                  ? null
                                  : () => _reviewIdentity(context, vm, false),
                              icon: const Icon(Icons.cancel_outlined, size: 18),
                              label: const Text('Reject'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
