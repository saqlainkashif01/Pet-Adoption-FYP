import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:petadoption/models/request_models/application_model.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/viewModel/application_view_model.dart';
import 'package:provider/provider.dart';
import '../helpers/locator.dart';
import '../services/dialog_service.dart';

class ApplicationPage extends StatefulWidget {
  final Meetup meet;

  const ApplicationPage({super.key, required this.meet});

  @override
  State<ApplicationPage> createState() => _ApplicationPageState();
}

class _ApplicationPageState extends State<ApplicationPage> {
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

  late TextEditingController professionController;
  late TextEditingController reasonController;
  late TextEditingController adopterEmailController;
  late TextEditingController donorEmailController;
  late TextEditingController petNameController;
  bool submitted = false;

  @override
  void initState() {
    super.initState();
    professionController = TextEditingController();
    reasonController = TextEditingController();
    adopterEmailController =
        TextEditingController(text: widget.meet.adopterEmail);
    donorEmailController = TextEditingController(text: widget.meet.donorEmail);
    petNameController = TextEditingController(text: widget.meet.petName);

    if (widget.meet.application != null) {
      submitted = widget.meet.application?.verificationStatus?.toLowerCase() !=
          'rejected';
      professionController.text = widget.meet.application?.profession ?? "";
      reasonController.text = widget.meet.application?.reason ?? "";
    }
  }

  @override
  void dispose() {
    professionController.dispose();
    reasonController.dispose();
    adopterEmailController.dispose();
    donorEmailController.dispose();
    petNameController.dispose();
    super.dispose();
  }

  Future<void> _submitOrSave(ApplicationViewModel viewModel,
      {String? statusOverride}) async {
    if (!formKey.currentState!.validate()) return;
    final admin = viewModel.isAdmin();
    final existing = widget.meet.application;
    final input = ApplicationModel(
      applicationId: existing?.applicationId,
      userId: widget.meet.adopterId,
      meetupId: widget.meet.meetupId,
      profession: professionController.text.trim(),
      reason: reasonController.text.trim(),
      verificationStatus: admin
          ? (statusOverride ?? existing?.verificationStatus ?? 'Pending')
          : null,
    );
    final saved = existing?.applicationId != null
        ? await viewModel.updateApplication(input)
        : await viewModel.addApplication(input);
    if (saved == null || !mounted) return;
    setState(() {
      widget.meet.application = saved;
      submitted = saved.verificationStatus?.toLowerCase() != 'rejected';
    });
    locator<IDialogService>().showCustomPetDialog(
        'Application saved and linked to this meetup.');
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ApplicationViewModel>();

    return SafeArea(
      child: Scaffold(
        key: scaffoldKey,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/bg.png',
              fit: BoxFit.cover,
            ),
            SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 32),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  _buildHeaderImage(),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: const Color.fromARGB(255, 255, 247, 240),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: Colors.brown.withValues(alpha: 0.12),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF5D1F00).withValues(alpha: 0.08),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildTitleHeader(),
                        const SizedBox(height: 14),
                        _buildStatusSection(),
                        const SizedBox(height: 16),
                        _buildApplicationForm(viewModel),
                        const SizedBox(height: 20),
                        _buildBottomAction(viewModel),
                        if (viewModel.isAdmin()) ...[
                          const SizedBox(height: 16),
                          _buildAdminEdit(viewModel),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 12,
              left: 16,
              child: GestureDetector(
                onTap: () => navigationService.pop(),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: const Color(0xFF5D1F00),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderImage() {
    return Image.asset(
      'assets/images/application.png',
      height: 140,
      fit: BoxFit.contain,
    );
  }

  Widget _buildTitleHeader() {
    return Column(
      children: const [
        Text(
          "Adoption Application",
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFF411801),
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        SizedBox(height: 4),
        Text(
          "Formal adoption request details",
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFF8D6E63),
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusSection() {
    final status =
        widget.meet.application?.verificationStatus?.trim().toLowerCase();
    if (widget.meet.application == null || status == null || status.isEmpty) {
      return const SizedBox.shrink();
    }

    Widget pill;
    Widget? feedback;

    if (status == 'approved') {
      pill = Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFDCFCE7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF22C55E), width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.check_circle_rounded,
                size: 16, color: Color(0xFF15803D)),
            SizedBox(width: 6),
            Text(
              "Approved",
              style: TextStyle(
                color: Color(0xFF15803D),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    } else if (status == 'rejected') {
      pill = Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFFEE2E2),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFEF4444), width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.cancel_rounded, size: 16, color: Color(0xFFB91C1C)),
            SizedBox(width: 6),
            Text(
              "Rejected",
              style: TextStyle(
                color: Color(0xFFB91C1C),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
      feedback = Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF1F2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFECDD3)),
        ),
        child: Row(
          children: const [
            Icon(Icons.info_outline_rounded,
                color: Color(0xFFBE123C), size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'This application was rejected. Correct your answers and resubmit for review.',
                style: TextStyle(
                  color: Color(0xFFBE123C),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      pill = Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF59E0B), width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.hourglass_top_rounded,
                size: 16, color: Color(0xFFB45309)),
            SizedBox(width: 6),
            Text(
              "Pending Admin Review",
              style: TextStyle(
                color: Color(0xFFB45309),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Center(child: pill),
        if (feedback != null) feedback,
      ],
    );
  }

  Widget _buildApplicationForm(ApplicationViewModel viewModel) {
    final admin = viewModel.isAdmin();
    final isFieldReadOnly = submitted && !admin;

    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DefaultTextInput(
            controller: adopterEmailController,
            labelText: "Adopter Email",
            hintText: "Adopter Email",
            readOnly: true,
            icon: Icons.email_outlined,
            fillColor: Colors.brown.withValues(alpha: 0.05),
            borderColor: Colors.brown.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(14),
            iconColor: const Color(0xFF5D1F00).withValues(alpha: 0.65),
            validator: (value) =>
                value == null || value.isEmpty ? 'Enter Adopter Email' : null,
          ),
          const SizedBox(height: 12),
          DefaultTextInput(
            controller: donorEmailController,
            labelText: "Donor Email",
            hintText: "Donor Email",
            readOnly: true,
            icon: Icons.email_outlined,
            fillColor: Colors.brown.withValues(alpha: 0.05),
            borderColor: Colors.brown.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(14),
            iconColor: const Color(0xFF5D1F00).withValues(alpha: 0.65),
            validator: (value) =>
                value == null || value.isEmpty ? 'Enter Donor Email' : null,
          ),
          const SizedBox(height: 12),
          DefaultTextInput(
            controller: petNameController,
            labelText: "Pet Name",
            hintText: "Pet Name",
            readOnly: true,
            icon: Icons.pets,
            fillColor: Colors.brown.withValues(alpha: 0.05),
            borderColor: Colors.brown.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(14),
            iconColor: const Color(0xFF5D1F00).withValues(alpha: 0.65),
            validator: (value) =>
                value == null || value.isEmpty ? 'Enter Pet Name' : null,
          ),
          const SizedBox(height: 12),
          DefaultTextInput(
            controller: professionController,
            labelText: 'Profession',
            hintText: "Enter your Profession",
            readOnly: isFieldReadOnly,
            icon: Icons.work_outline,
            fillColor: isFieldReadOnly
                ? Colors.brown.withValues(alpha: 0.05)
                : Colors.white,
            borderColor: isFieldReadOnly
                ? Colors.brown.withValues(alpha: 0.15)
                : Colors.brown.withValues(alpha: 0.25),
            focusedBorderColor: const Color(0xFF5D1F00),
            borderRadius: BorderRadius.circular(14),
            iconColor: isFieldReadOnly
                ? const Color(0xFF5D1F00).withValues(alpha: 0.65)
                : const Color(0xFF5D1F00),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter your profession'
                : value.trim().length > 255
                    ? 'Use at most 255 characters'
                    : null,
          ),
          const SizedBox(height: 12),
          DefaultTextInput(
            controller: reasonController,
            labelText: 'Reason for application',
            hintText: 'Why are you requesting an application review?',
            readOnly: isFieldReadOnly,
            icon: Icons.note_alt_outlined,
            maxLines: 5,
            align: TextAlign.left,
            alignLabelWithHint: true,
            contentPadding: const EdgeInsets.all(16),
            fillColor: isFieldReadOnly
                ? Colors.brown.withValues(alpha: 0.05)
                : Colors.white,
            borderColor: isFieldReadOnly
                ? Colors.brown.withValues(alpha: 0.15)
                : Colors.brown.withValues(alpha: 0.25),
            focusedBorderColor: const Color(0xFF5D1F00),
            borderRadius: BorderRadius.circular(14),
            iconColor: isFieldReadOnly
                ? const Color(0xFF5D1F00).withValues(alpha: 0.65)
                : const Color(0xFF5D1F00),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Explain your request'
                : value.trim().length > 5000
                    ? 'Use at most 5000 characters'
                    : null,
          ),
        ],
      ),
    );
  }

  Widget _buildBottomAction(ApplicationViewModel viewModel) {
    final admin = viewModel.isAdmin();
    if (admin) {
      return const SizedBox.shrink();
    }

    final status =
        widget.meet.application?.verificationStatus?.trim().toLowerCase();
    final isApproved = status == 'approved';
    final isRejected = status == 'rejected';

    if (isApproved) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        decoration: BoxDecoration(
          color: const Color(0xFFF0FDF4),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF86EFAC), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.green.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.check_circle_rounded,
                color: Color(0xFF15803D), size: 22),
            SizedBox(width: 10),
            Text(
              "Application Approved",
              style: TextStyle(
                color: Color(0xFF15803D),
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
      );
    }

    final bool isActionDisabled = viewModel.busy || submitted;

    String buttonLabel;
    if (viewModel.busy) {
      buttonLabel = 'Saving...';
    } else if (submitted) {
      buttonLabel = 'Submitted — Awaiting Review';
    } else if (widget.meet.application != null || isRejected) {
      buttonLabel = 'Resubmit application';
    } else {
      buttonLabel = 'Submit Application';
    }

    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF5D1F00),
        foregroundColor: Colors.white,
        disabledBackgroundColor:
            const Color(0xFF5D1F00).withValues(alpha: 0.15),
        disabledForegroundColor: const Color(0xFF5D1F00).withValues(alpha: 0.5),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        elevation: isActionDisabled ? 0 : 2,
        minimumSize: const Size(double.infinity, 52),
      ),
      onPressed: isActionDisabled ? null : () => _submitOrSave(viewModel),
      child: Text(
        buttonLabel,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildAdminEdit(ApplicationViewModel viewModel) {
    final statuses = ['Pending', 'Rejected', 'Approved'];
    String? selectedStatus =
        widget.meet.application?.verificationStatus ?? 'Pending';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.brown.withValues(alpha: 0.15),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF5D1F00).withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(
                Icons.admin_panel_settings_outlined,
                color: Color(0xFF5D1F00),
                size: 22,
              ),
              SizedBox(width: 8),
              Text(
                "Admin Section",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF411801),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          StatefulBuilder(
            builder: (context, setChipState) {
              return Wrap(
                spacing: 12,
                runSpacing: 10,
                children: statuses.map((status) {
                  final isSelected = selectedStatus == status;
                  Color activeColor;
                  if (status == 'Approved') {
                    activeColor = const Color(0xFF15803D);
                  } else if (status == 'Rejected') {
                    activeColor = const Color(0xFFB91C1C);
                  } else {
                    activeColor = const Color(0xFFB45309);
                  }

                  return ChoiceChip(
                    label: Text(status),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) {
                        setChipState(() {
                          selectedStatus = status;
                        });
                        setState(() {
                          if (widget.meet.application != null) {
                            widget.meet.application!.verificationStatus =
                                status;
                          }
                        });
                        viewModel.notifyListeners();
                      }
                    },
                    selectedColor: activeColor,
                    backgroundColor: Colors.brown.withValues(alpha: 0.05),
                    side: BorderSide(
                      color: isSelected
                          ? Colors.transparent
                          : Colors.brown.withValues(alpha: 0.2),
                    ),
                    labelStyle: TextStyle(
                      color:
                          isSelected ? Colors.white : const Color(0xFF411801),
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                viewModel.userInfo(widget.meet.application?.userId ?? "");
              },
              icon: const Icon(
                Icons.person_search_outlined,
                color: Color(0xFFB45309),
                size: 18,
              ),
              label: const Text(
                "User Information",
                style: TextStyle(
                  color: Color(0xFFB45309),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5D1F00),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 2,
              minimumSize: const Size(double.infinity, 50),
            ),
            onPressed: viewModel.busy
                ? null
                : () =>
                    _submitOrSave(viewModel, statusOverride: selectedStatus),
            child: Text(
              viewModel.busy ? 'Saving...' : 'Save review',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
