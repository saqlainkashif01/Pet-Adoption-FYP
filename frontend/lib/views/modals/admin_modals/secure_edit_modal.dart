// ignore_for_file: deprecated_member_use

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:petadoption/views/widgets/listing_location_map_picker.dart';
import 'package:petadoption/helpers/date_formatter.dart';
import 'package:petadoption/helpers/local_image.dart';
import 'package:petadoption/models/message.dart';
import 'package:petadoption/models/response_models/secure_meetup.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:provider/provider.dart';
import '../../../helpers/locator.dart';
import '../../../models/response_models/meetup.dart';
import '../../../services/global_service.dart';
import '../../../viewModel/profile_view_model.dart';

import '../../../viewModel/admin_view_models/secureMeetup_admin_view_model.dart';

class SecureEdit extends StatefulWidget {
  final SecureMeetup meetup;
  const SecureEdit({super.key, required this.meetup});

  @override
  State<SecureEdit> createState() => _SecureEditState();
}

class _SecureEditState extends State<SecureEdit> {
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  late TextEditingController currentAddressController;
  late TextEditingController meetupIdController;
  late TextEditingController rejectionReasonController;

  double? _latitude;
  double? _longitude;

  @override
  void initState() {
    super.initState();
    final viewModel = context.read<SecureMeetupAdminViewModel>();
    viewModel.setSecureMeetup(widget.meetup);
    viewModel.isEdit = true;

    final initialAddress = widget.meetup.currentAddress ??
        widget.meetup.location ??
        widget.meetup.meetupinfo?.location ??
        "";

    currentAddressController = TextEditingController(text: initialAddress);
    meetupIdController =
        TextEditingController(text: widget.meetup.meetupId ?? "");
    rejectionReasonController =
        TextEditingController(text: widget.meetup.rejectionReason ?? "");

    _latitude = double.tryParse(
        widget.meetup.latitude ?? widget.meetup.meetupinfo?.latitude ?? '');
    _longitude = double.tryParse(
        widget.meetup.longitude ?? widget.meetup.meetupinfo?.longitude ?? '');
  }

  @override
  void dispose() {
    currentAddressController.dispose();
    meetupIdController.dispose();
    rejectionReasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<SecureMeetupAdminViewModel>();
    final actor = locator<GlobalService>().getuser();
    final isParticipant = widget.meetup.meetupinfo == null ||
        widget.meetup.meetupinfo?.adopterId == actor?.userId ||
        widget.meetup.meetupinfo?.donorId == actor?.userId ||
        widget.meetup.submittedBy == null ||
        widget.meetup.submittedBy == actor?.userId;
    if (actor?.role?.toLowerCase() != 'admin' && !isParticipant) {
      return Scaffold(
        appBar: AppBar(title: const Text('Verification status')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Status: ${widget.meetup.approval ?? "Pending"}\nIdentity documents are private to their owner and administrators.',
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFAF4F0),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            spacing: 20,
            children: [
              _buildHeader(viewModel),
              _buildMeetupInfoCard(),
              _buildKycVerifiedBanner(),
              _buildDualConfirmationBanner(viewModel),
              _buildCharacterImage(
                viewModel,
                viewModel.proofPicPath,
                viewModel.meetup?.proofPicUrl ?? widget.meetup.proofPicUrl,
                'assets/images/donor.png',
                "proofPicPath",
                Icons.verified_user,
                "Proof Picture — Upload a photo of the pet with the adopter",
              ),
              _buildLocationCard(viewModel),
              _buildUpdateForm(viewModel),
              const SizedBox(height: 6),
              _buildPaymentRequiredBanner(),
              _buildDualPartyActionSection(viewModel),
              if (viewModel.isAdmin()) ...[
                _buildUpdateButton(viewModel),
                _buildAdminEdit(viewModel),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(SecureMeetupAdminViewModel viewModel) {
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.brown),
          onPressed: () => Navigator.pop(context),
        ),
        const SizedBox(width: 8),
        const Text(
          "Secure Meetup",
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.brown,
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: viewModel.setEdit,
          child: Icon(
            Icons.edit,
            size: 30,
            color: viewModel.isEdit ? Colors.brown : Colors.grey,
          ),
        ),
      ],
    );
  }

  Widget _buildMeetupInfoCard() {
    final info = widget.meetup.meetupinfo;
    final petName = info?.petName;
    final time = widget.meetup.time ?? info?.time;
    final location = widget.meetup.currentAddress ?? widget.meetup.location ?? info?.location;
    if (petName == null && time == null && location == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.brown.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (petName != null && petName.isNotEmpty)
            Row(
              children: [
                const Icon(Icons.pets, size: 18, color: Colors.brown),
                const SizedBox(width: 8),
                Text(
                  petName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.brown,
                  ),
                ),
              ],
            ),
          if (time != null && time.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.access_time, size: 16, color: Colors.brown),
                const SizedBox(width: 8),
                Text(
                  formatMeetupDateTime(time),
                  style: const TextStyle(fontSize: 14, color: Colors.black87),
                ),
              ],
            ),
          ],
          if (location != null && location.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.location_on, size: 16, color: Colors.brown),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    location,
                    style: const TextStyle(fontSize: 14, color: Colors.black87),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCharacterImage(
    SecureMeetupAdminViewModel viewModel,
    String? path,
    String? url,
    String defaultImage,
    String type,
    IconData icon,
    String heading,
  ) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        spacing: 10,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.brown, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  heading,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.brown,
                  ),
                ),
              ),
            ],
          ),
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: path != null
                  ? Image(image: localImageProvider(path),
                      height: 150, width: double.infinity, fit: BoxFit.cover)
                  : (url != null && url.isNotEmpty)
                      ? AppNetworkImage(
                          imageUrl: url,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          placeholder: (context, _) => const Center(
                            child: CupertinoActivityIndicator(
                              radius: 14,
                              color: Color(0xFF3E2723),
                            ),
                          ),
                          errorWidget: (_, __, ___) => Image.asset(
                            defaultImage,
                            height: 120,
                            fit: BoxFit.contain,
                          ),
                        )
                      : Image.asset(
                          defaultImage,
                          height: 120,
                          fit: BoxFit.contain,
                        ),
            ),
          ),
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: viewModel.isEdit
                    ? () => viewModel.savePetImagePath(type)
                    : null,
                icon: const Icon(Icons.upload_file),
                label: Text(path != null ? "Change Image" : "Upload Image"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.brown,
                  foregroundColor: Colors.white,
                ),
              ),
              if (path != null) ...[
                const SizedBox(width: 10),
                IconButton(
                  onPressed: viewModel.isEdit
                      ? () => viewModel.removeImagePath(type)
                      : null,
                  icon: const Icon(Icons.delete, color: Colors.red),
                ),
              ],
            ],
          )
        ],
      ),
    );
  }

  Widget _buildKycVerifiedBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade300),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_user, color: Colors.green.shade700, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Identity Pre-Verified via KYC (Donor & Adopter)',
              style: TextStyle(
                color: Colors.green.shade900,
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDualConfirmationBanner(SecureMeetupAdminViewModel viewModel) {
    final live = viewModel.meetup ?? widget.meetup;
    final donorDone = live.donorConfirmed || widget.meetup.donorConfirmed;
    final adopterDone = live.adopterConfirmed || widget.meetup.adopterConfirmed;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.brown.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Handover Verification Progress',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: Colors.brown,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              _confirmPill('Donor Confirmed', donorDone),
              _confirmPill('Adopter Confirmed', adopterDone),
            ],
          ),
        ],
      ),
    );
  }

  Widget _confirmPill(String label, bool done) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: done ? Colors.green.shade50 : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: done ? Colors.green.shade400 : Colors.orange.shade300,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            done ? Icons.check_circle : Icons.hourglass_bottom,
            size: 16,
            color: done ? Colors.green.shade700 : Colors.orange.shade800,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: done ? Colors.green.shade900 : Colors.orange.shade900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationCard(SecureMeetupAdminViewModel viewModel) {
    return ListingLocationMapPicker(
      title: 'Handover Location & Map Pin',
      searchLabel: 'Meetup Location / Address',
      searchHint: 'Search venue, use GPS, or tap map to pin',
      initialLatitude: _latitude,
      initialLongitude: _longitude,
      initialLabel: currentAddressController.text.trim().isNotEmpty
          ? currentAddressController.text.trim()
          : null,
      enabled: viewModel.isEdit,
      onLocationChanged: (lat, lng, label) {
        _latitude = lat;
        _longitude = lng;
        currentAddressController.text = label;
      },
    );
  }

  Widget _buildUpdateForm(SecureMeetupAdminViewModel viewModel) {
    return Form(
      key: formKey,
      child: Column(
        spacing: 15,
        children: [
          DefaultTextInput(
            controller: meetupIdController,
            labelText: "Meetup ID",
            hintText: "Auto-generated ID",
            readOnly: true,
            icon: Icons.pets,
          ),
          DefaultTextInput(
            controller: currentAddressController,
            labelText: "Meetup Location / Address",
            hintText: "Tap 'Use Current Location' or enter address",
            enabled: viewModel.isEdit,
            icon: Icons.home,
            validator: (value) =>
                value!.isEmpty ? "Please confirm meetup location" : null,
          ),
        ],
      ),
    );
  }

  Future<void> _handleDonorMarkDone(SecureMeetupAdminViewModel viewModel) async {
    final missing = <String>[];

    final hasProofPic = (viewModel.proofPicPath != null &&
            viewModel.proofPicPath!.trim().isNotEmpty) ||
        (viewModel.meetup?.proofPicUrl != null &&
            viewModel.meetup!.proofPicUrl!.trim().isNotEmpty) ||
        (widget.meetup.proofPicUrl != null &&
            widget.meetup.proofPicUrl!.trim().isNotEmpty);
    if (!hasProofPic) {
      missing.add("Proof Picture (Pet with adopter)");
    }

    if (currentAddressController.text.trim().isEmpty) {
      missing.add("Meetup Location");
    }

    formKey.currentState?.validate();

    if (missing.isNotEmpty) {
      await locator<IDialogService>().showAlert(
        Message(
          title: "Required Information Missing",
          description:
              "Please provide the following required item(s):\n\n• ${missing.join('\n• ')}",
          okText: "OK",
        ),
      );
      return;
    }

    final ok = await viewModel.confirmHandover(
      secure: viewModel.meetup ?? widget.meetup,
      currentAddress: currentAddressController.text.trim(),
      latitudeStr: _latitude?.toString(),
      longitudeStr: _longitude?.toString(),
      roleOverride: 'donor',
    );
    if (ok && mounted) {
      setState(() {});
    }
  }

  Future<void> _handleAdopterConfirm(SecureMeetupAdminViewModel viewModel) async {
    final ok = await viewModel.confirmHandover(
      secure: viewModel.meetup ?? widget.meetup,
      currentAddress: currentAddressController.text.trim(),
      latitudeStr: _latitude?.toString(),
      longitudeStr: _longitude?.toString(),
      roleOverride: 'adopter',
    );
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Secure Meetup completed! Pet marked as Adopted.'),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop(true);
    }
  }

  Meetup? _liveMeetupInfo() {
    final base = widget.meetup.meetupinfo;
    final targetId = (widget.meetup.meetupId ?? base?.meetupId ?? '').trim();
    if (targetId.isEmpty) return base;
    try {
      final meets = locator<ProfileViewModel>().meets ?? const <Meetup>[];
      for (final m in meets) {
        if ((m.meetupId ?? '').trim() == targetId) return m;
      }
    } catch (_) {}
    return base;
  }

  bool _isPaymentRequiredAndUnpaid() {
    final info = _liveMeetupInfo();
    if (info == null) return false;
    if (info.isFreeAdoption) return false;
    return !info.isPaymentConfirmed;
  }

  Widget _buildPaymentRequiredBanner() {
    if (!_isPaymentRequiredAndUnpaid()) return const SizedBox.shrink();
    final info = _liveMeetupInfo()!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD84315).withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.payments_outlined, color: Color(0xFFD84315), size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Payment Required Before Handover',
                  style: TextStyle(
                    color: Color(0xFFD84315),
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Care fee payment must be completed and verified before completing Secure Meetup handover.',
            style: TextStyle(
              color: Color(0xFF5D2906),
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                locator<ProfileViewModel>().gotoPaymentPage(info);
              },
              icon: const Icon(Icons.payment, size: 18),
              label: const Text(
                'Open Payment Screen',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFD84315),
                side: const BorderSide(color: Color(0xFFD84315)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDualPartyActionSection(SecureMeetupAdminViewModel viewModel) {
    final paymentBlocked = _isPaymentRequiredAndUnpaid();
    final actor = locator<GlobalService>().getuser();
    final info = widget.meetup.meetupinfo;
    final actorId = actor?.userId.toString().trim() ?? '';
    final isDonor = (info?.donorId != null &&
            info!.donorId!.toString().trim() == actorId) ||
        (info == null &&
            ['donor', 'ngo'].contains(actor?.role?.toLowerCase()));
    final isAdopter = (info?.adopterId != null &&
            info!.adopterId!.toString().trim() == actorId) ||
        (!isDonor && actor?.role?.toLowerCase() == 'adopter');

    final live = viewModel.meetup ?? widget.meetup;
    final donorDone = live.donorConfirmed || widget.meetup.donorConfirmed;
    final adopterDone = live.adopterConfirmed || widget.meetup.adopterConfirmed;

    if (donorDone && adopterDone) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.green.shade400),
        ),
        child: Row(
          children: [
            Icon(Icons.verified, color: Colors.green.shade700, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Adopted & Completed — Secure Meetup handover confirmed by both parties!',
                style: TextStyle(
                  color: Colors.green.shade900,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (isDonor) {
      if (!donorDone) {
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: (viewModel.busy || paymentBlocked)
                ? null
                : () => _handleDonorMarkDone(viewModel),
            icon: viewModel.busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CupertinoActivityIndicator(
                      radius: 9,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_circle_outline),
            label: Text(
              viewModel.busy ? 'Submitting...' : 'Mark Handover Done',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.brown,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        );
      }
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.orange.shade300),
        ),
        child: Row(
          children: [
            Icon(Icons.hourglass_top, color: Colors.orange.shade800, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Waiting for Adopter to confirm handover',
                style: TextStyle(
                  color: Colors.orange.shade900,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (isAdopter) {
      if (donorDone && !adopterDone) {
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: (viewModel.busy || paymentBlocked)
                ? null
                : () => _handleAdopterConfirm(viewModel),
            icon: viewModel.busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CupertinoActivityIndicator(
                      radius: 9,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.verified_outlined),
            label: Text(
              viewModel.busy ? 'Confirming...' : 'Confirm Secure Meetup',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        );
      }
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.orange.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.orange.shade300),
        ),
        child: Row(
          children: [
            Icon(Icons.hourglass_empty,
                color: Colors.orange.shade800, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Waiting for Donor to upload proof photo & mark handover done.',
                style: TextStyle(
                  color: Colors.orange.shade900,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Future<void> _handleUpdate(SecureMeetupAdminViewModel viewModel) async {
    final missing = <String>[];

    final hasProofPic = (viewModel.proofPicPath != null &&
            viewModel.proofPicPath!.trim().isNotEmpty) ||
        (viewModel.meetup?.proofPicUrl != null &&
            viewModel.meetup!.proofPicUrl!.trim().isNotEmpty) ||
        (widget.meetup.proofPicUrl != null &&
            widget.meetup.proofPicUrl!.trim().isNotEmpty);
    if (!hasProofPic) {
      missing.add("Proof Picture (Pet with adopter)");
    }

    if (currentAddressController.text.trim().isEmpty) {
      missing.add("Meetup Location");
    }

    formKey.currentState?.validate();

    if (missing.isNotEmpty) {
      await locator<IDialogService>().showAlert(
        Message(
          title: "Required Information Missing",
          description:
              "Please provide the following required item(s) to update status:\n\n• ${missing.join('\n• ')}",
          okText: "OK",
        ),
      );
      return;
    }

    final target = viewModel.meetup ?? widget.meetup;
    target.latitude = _latitude?.toString() ?? target.latitude;
    target.longitude = _longitude?.toString() ?? target.longitude;

    final success = await viewModel.updateSecureMeetup(
      widget.meetup.phoneNumber ?? "",
      currentAddressController.text.trim(),
      rejectionReasonController.text.trim(),
      target,
    );

    if (success && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Widget _buildUpdateButton(SecureMeetupAdminViewModel viewModel) {
    return ElevatedButton.icon(
      onPressed: viewModel.busy ? null : () => _handleUpdate(viewModel),
      icon: viewModel.busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CupertinoActivityIndicator(
                radius: 9,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.save),
      label: Text(viewModel.busy ? "Updating..." : "Update Status"),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.brown,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildAdminEdit(SecureMeetupAdminViewModel viewModel) {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withValues(alpha: 0.2),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Admin Section Title
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Admin Section",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.blueGrey.shade700,
                  ),
                ),
                InkWell(
                    onTap: () async {
                      await viewModel.getMeetup(widget.meetup.meetupId ?? "");
                    },
                    child: Icon(
                      Icons.link_rounded,
                      color: Colors.blue,
                      size: 24,
                    )),
              ],
            ),
            const SizedBox(height: 20),

            // Buttons Row
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => viewModel.getisApproved(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: viewModel
                            .getColor(viewModel.meetup!.approval ?? ""),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          viewModel.meetup!.approval ?? "",
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // More Info Button

            DefaultTextInput(
              controller: rejectionReasonController,
              hintText: "Rejection Reason",
              labelText: "Rejection Reason",
              keyboardType: TextInputType.phone,
              icon: Icons.cancel_rounded,
            ),
          ],
        ),
      ),
    );
  }
}

