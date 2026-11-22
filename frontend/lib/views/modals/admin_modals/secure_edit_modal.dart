// ignore_for_file: deprecated_member_use

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:petadoption/helpers/date_formatter.dart';
import 'package:petadoption/helpers/local_image.dart';
import 'package:petadoption/models/message.dart';
import 'package:petadoption/models/response_models/secure_meetup.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:provider/provider.dart';
import '../../../helpers/locator.dart';
import '../../../services/global_service.dart';

import '../../../viewModel/admin_view_models/secureMeetup_admin_view_model.dart';

class SecureEdit extends StatefulWidget {
  final SecureMeetup meetup;
  const SecureEdit({super.key, required this.meetup});

  @override
  State<SecureEdit> createState() => _SecureEditState();
}

class _SecureEditState extends State<SecureEdit> {
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  late TextEditingController phoneNumberController;
  late TextEditingController currentAddressController;
  late TextEditingController meetupIdController;
  late TextEditingController rejectionReasonController;

  @override
  void initState() {
    super.initState();
    final viewModel = context.read<SecureMeetupAdminViewModel>();
    viewModel.setSecureMeetup(widget.meetup);
    viewModel.isEdit = true;

    phoneNumberController =
        TextEditingController(text: widget.meetup.phoneNumber ?? "");
    currentAddressController =
        TextEditingController(text: widget.meetup.currentAddress ?? "");
    meetupIdController =
        TextEditingController(text: widget.meetup.meetupId ?? "");
    rejectionReasonController =
        TextEditingController(text: widget.meetup.rejectionReason ?? "");
  }

  @override
  void dispose() {
    phoneNumberController.dispose();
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
              _buildCharacterImage(
                viewModel,
                viewModel.proofPicPath,
                viewModel.meetup?.proofPicUrl ?? widget.meetup.proofPicUrl,
                'assets/images/donor.png',
                "proofPicPath",
                Icons.verified_user,
                "Proof Picture — Upload a photo of the pet with the adopter",
              ),
              _buildCharacterImage(
                viewModel,
                viewModel.adopterIdPath,
                viewModel.meetup?.adopterIdFrontUrl ?? widget.meetup.adopterIdFrontUrl,
                'assets/images/user_verif.png',
                "adopterIdPath",
                Icons.credit_card,
                "Adopter Front CNIC Card",
              ),
              _buildCharacterImage(
                viewModel,
                viewModel.adopterIdBackPath,
                viewModel.meetup?.adopterIdBackUrl ?? widget.meetup.adopterIdBackUrl,
                'assets/images/user_verif.png',
                "adopterIdBackPath",
                Icons.credit_card_outlined,
                "Adopter Back CNIC Card",
              ),
              _buildUpdateForm(viewModel),
              const SizedBox(height: 10),
              _buildUpdateButton(viewModel),
              if (viewModel.isAdmin()) _buildAdminEdit(viewModel)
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
            labelText: "Current Address",
            hintText: "Enter adopter's current address",
            enabled: viewModel.isEdit,
            icon: Icons.home,
            validator: (value) =>
                value!.isEmpty ? "Please enter current address" : null,
          ),
          DefaultTextInput(
            controller: phoneNumberController,
            labelText: "Phone Number",
            hintText: "Enter adopter's phone number",
            enabled: viewModel.isEdit,
            icon: Icons.phone,
            keyboardType: TextInputType.phone,
            validator: (value) =>
                value!.isEmpty ? "Please enter phone number" : null,
          ),
        ],
      ),
    );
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

    final hasFrontCnic = (viewModel.adopterIdPath != null &&
            viewModel.adopterIdPath!.trim().isNotEmpty) ||
        (viewModel.meetup?.adopterIdFrontUrl != null &&
            viewModel.meetup!.adopterIdFrontUrl!.trim().isNotEmpty) ||
        (widget.meetup.adopterIdFrontUrl != null &&
            widget.meetup.adopterIdFrontUrl!.trim().isNotEmpty);
    if (!hasFrontCnic) {
      missing.add("Adopter Front CNIC Card");
    }

    final hasBackCnic = (viewModel.adopterIdBackPath != null &&
            viewModel.adopterIdBackPath!.trim().isNotEmpty) ||
        (viewModel.meetup?.adopterIdBackUrl != null &&
            viewModel.meetup!.adopterIdBackUrl!.trim().isNotEmpty) ||
        (widget.meetup.adopterIdBackUrl != null &&
            widget.meetup.adopterIdBackUrl!.trim().isNotEmpty);
    if (!hasBackCnic) {
      missing.add("Adopter Back CNIC Card");
    }

    if (currentAddressController.text.trim().isEmpty) {
      missing.add("Current Address");
    }

    if (phoneNumberController.text.trim().isEmpty) {
      missing.add("Phone Number");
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

    final success = await viewModel.updateSecureMeetup(
      phoneNumberController.text.trim(),
      currentAddressController.text.trim(),
      rejectionReasonController.text.trim(),
      viewModel.meetup ?? widget.meetup,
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

