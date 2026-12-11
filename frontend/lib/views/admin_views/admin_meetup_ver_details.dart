import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/admin_ui.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:petadoption/helpers/date_formatter.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/response_models/meetup_verification.dart';
import 'package:petadoption/viewModel/admin_view_models/meetup_verification_model.dart';

MeetupVerificationViewModel get _ver => locator<MeetupVerificationViewModel>();

class MeetupVerificationDetailPage extends StatefulWidget {
  final MeetupVerification meetupVerification;

  const MeetupVerificationDetailPage({
    super.key,
    required this.meetupVerification,
  });

  @override
  State<MeetupVerificationDetailPage> createState() =>
      _MeetupVerificationDetailPageState();
}

class _MeetupVerificationDetailPageState
    extends State<MeetupVerificationDetailPage> {
  late String currentStatus;
  String? _submittingStatus;

  final Color darkBrown = const Color(0xFF4E342E);
  final Color lightBrown = const Color(0xFFD7CCC8);
  final Color whiteColor = Colors.white;

  String _formatCurrency(num? amount) {
    if (amount == null || amount == 0) return 'PKR 0';
    final formatted = amount.toInt().toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    return 'PKR $formatted';
  }

  @override
  void initState() {
    super.initState();
    currentStatus =
        widget.meetupVerification.adopterVerificationStatus?.toLowerCase() ??
            "pending";
  }

  Widget _buildStatusChip(String label, String status, IconData icon) {
    final normalized = status.trim().isEmpty ? "Pending" : status.trim();
    IconData displayIcon = icon;
    Color color;

    switch (normalized.toLowerCase()) {
      case "approved":
      case "completed":
      case "verified":
      case "done":
      case "paid":
        color = Colors.green.shade600;
        displayIcon = Icons.check_circle;
        break;
      case "rejected":
      case "not done":
      case "not paid":
        color = Colors.red.shade600;
        displayIcon = Icons.cancel;
        break;
      case "pending":
      default:
        color = Colors.orange.shade600;
        displayIcon = Icons.hourglass_bottom;
        break;
    }

    return Chip(
      avatar: Icon(displayIcon, color: Colors.white, size: 18),
      label: Text(
        "$label: ${normalized[0].toUpperCase()}${normalized.substring(1)}",
        style: const TextStyle(color: Colors.white, fontSize: 13),
      ),
      backgroundColor: color,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      elevation: 2,
      shadowColor: Colors.black45,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  Future<void> _submitDecision(String targetStatus) async {
    if (_submittingStatus != null) return;
    final prevAdmin = widget.meetupVerification.adminVerificationStatus;
    final prevAdopter = widget.meetupVerification.adopterVerificationStatus;

    setState(() {
      _submittingStatus = targetStatus;
      widget.meetupVerification.adminVerificationStatus = targetStatus;
      widget.meetupVerification.adopterVerificationStatus = targetStatus;
    });

    final result =
        await _ver.updateMeetupVerification(widget.meetupVerification);
    if (!mounted) return;

    setState(() {
      _submittingStatus = null;
      if (result.success) {
        currentStatus = targetStatus.toLowerCase();
      } else {
        widget.meetupVerification.adminVerificationStatus = prevAdmin;
        widget.meetupVerification.adopterVerificationStatus = prevAdopter;
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor:
            result.success ? Colors.green.shade700 : Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildAdminStatusBanner(String adminStatus) {
    final normalized = adminStatus.trim().toLowerCase();
    final isApproved = normalized == 'approved' || normalized == 'verified';
    final isRejected = normalized == 'rejected';
    final Color statusColor = isApproved
        ? const Color(0xFF2E7D32)
        : (isRejected ? const Color(0xFFC62828) : const Color(0xFFEF6C00));
    final Color statusBg = isApproved
        ? const Color(0xFFE8F5E9)
        : (isRejected ? const Color(0xFFFFEBEE) : const Color(0xFFFFF3E0));
    final IconData statusIcon = isApproved
        ? Icons.check_circle_rounded
        : (isRejected ? Icons.cancel_rounded : Icons.hourglass_bottom_rounded);
    final String label = isApproved
        ? 'Approved'
        : (isRejected ? 'Rejected' : 'Pending');

    return AdminCard(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(statusIcon, color: statusColor, size: 22),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Admin Verification Status',
                  style: TextStyle(
                    fontSize: 13,
                    color: AdminTheme.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Final Review Decision',
                  style: TextStyle(
                    fontSize: 15,
                    color: AdminTheme.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: statusColor.withValues(alpha: 0.35)),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: statusColor,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value,
      {VoidCallback? onTap, bool showLink = false}) {
    final content = Row(
      children: [
        Icon(icon, size: 20, color: darkBrown),
        const SizedBox(width: 12),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                    text: "$label: ",
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                TextSpan(text: value),
              ],
            ),
            style: const TextStyle(fontSize: 15),
          ),
        ),
        if (showLink)
          GestureDetector(
            onTap: onTap,
            child: Icon(Icons.link, color: Colors.blueAccent),
          ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: content,
    );
  }

  Widget _buildHeader() {
    return AdminHeader(
      title: 'Meetup Verification Details',
      onBack: () => navigationService.pop(),
    );
  }

  Widget _sectionCard(String title, List<Widget> children) {
    return AdminCard(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  color: AdminTheme.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
          const Divider(color: AdminTheme.cardBorder, height: 20, thickness: 1),
          ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meetup = widget.meetupVerification;

    final adminStatus = currentStatus;
    final paymentStatus = meetup.paymentStatus ?? "Not Paid";
    final rawUserStatus = (meetup.userVerificationStatus ??
            meetup.userVerification?.verificationStatus ??
            meetup.adopterVerificationStatus ??
            "")
        .trim()
        .toLowerCase();
    final normalizedAdmin = adminStatus.trim().toLowerCase();
    final isAdminApproved =
        normalizedAdmin == "approved" || normalizedAdmin == "verified";
    final userVerificationStatus = (isAdminApproved ||
            rawUserStatus == "approved" ||
            rawUserStatus == "done" ||
            rawUserStatus == "verified")
        ? "Done"
        : (rawUserStatus == "pending"
            ? "Pending"
            : (rawUserStatus == "rejected" ? "Rejected" : "Pending"));
    final applicationVerificationStatus = meetup.applicationStatus ??
        meetup.application?.verificationStatus ??
        "Pending";

    final amount = meetup.paymentInfo?.amount ?? meetup.paymentAmount ?? 0;
    final isFreeAdoption = amount <= 0 || meetup.isFreeAdoption;

    return Scaffold(
      backgroundColor: AdminTheme.bgCream,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildAdminStatusBanner(adminStatus),

                  // Status Chips row
                  Wrap(
                    spacing: 14,
                    runSpacing: 10,
                    children: [
                      _buildStatusChip("Application",
                          applicationVerificationStatus, Icons.description),
                      _buildStatusChip("Handover Verification",
                          userVerificationStatus, Icons.person),
                      _buildStatusChip(
                          "Donor Confirmed",
                          meetup.donorConfirmed ? "Done" : "Pending",
                          Icons.volunteer_activism),
                      _buildStatusChip(
                          "Adopter Confirmed",
                          meetup.adopterConfirmed ? "Done" : "Pending",
                          Icons.how_to_reg),
                      _buildStatusChip("Admin Verification", adminStatus,
                          Icons.verified_user),
                      if (!isFreeAdoption && amount > 0)
                        _buildStatusChip("Payment", paymentStatus,
                            Icons.account_balance_wallet),
                    ],
                  ),

                  const SizedBox(height: 28),

                  _sectionCard("Verification Info", [
                    if (meetup.petName != null && meetup.petName!.isNotEmpty)
                      _infoRow(Icons.pets, "Pet", meetup.petName!),
                    if (meetup.adopterName != null &&
                        meetup.adopterName!.isNotEmpty)
                      _infoRow(Icons.person, "Adopter", meetup.adopterName!),
                    if (meetup.donorName != null &&
                        meetup.donorName!.isNotEmpty)
                      _infoRow(
                          Icons.volunteer_activism, "Donor", meetup.donorName!),
                    _infoRow(
                      Icons.confirmation_num,
                      "Meetup ID",
                      meetup.displayMeetupNumber != null
                          ? "Meetup #${meetup.displayMeetupNumber}"
                          : (meetup.meetupId != null ? "Meetup #${meetup.meetupId}" : "N/A"),
                    ),
                    if (meetup.time != null || meetup.createdAt != null)
                      _infoRow(
                        Icons.access_time,
                        "Meetup Date & Time",
                        formatMeetupDateTime(meetup.time ?? meetup.createdAt),
                      ),
                    _infoRow(Icons.verified_user, "Adopter Verification Status",
                        "${adminStatus[0].toUpperCase()}${adminStatus.substring(1)}"),
                    if (meetup.userVerification != null &&
                        meetup.userVerification?.userId != null)
                      _infoRow(
                        Icons.link,
                        "See Adopter",
                        "",
                        showLink: true,
                        onTap: () {
                          _ver.showLink(meetup.userVerification?.userId ?? "");
                        },
                      )
                  ]),

                  _sectionCard("Payment Info", [
                    if (isFreeAdoption)
                      _infoRow(Icons.favorite, "Adoption Type", "Free Adoption")
                    else ...[
                      _infoRow(Icons.payment, "Payment Status", paymentStatus),
                      _infoRow(Icons.account_balance_wallet, "Care Fee",
                          _formatCurrency(amount)),
                    ],
                  ]),

                  _sectionCard("Application Info", [
                    _infoRow(
                      Icons.assignment,
                      "Application ID",
                      meetup.displayApplicationNumber != null
                          ? "Application #${meetup.displayApplicationNumber}"
                          : (meetup.applicationId != null && meetup.applicationId!.isNotEmpty
                              ? "Application #${meetup.applicationId}"
                              : "N/A"),
                    ),
                    _infoRow(
                        Icons.verified_outlined,
                        "Application Verification Status",
                        "${applicationVerificationStatus[0].toUpperCase()}${applicationVerificationStatus.substring(1)}"),
                    _infoRow(
                      Icons.link,
                      "Go to Application",
                      "",
                      showLink: true,
                      onTap: () {
                        _ver.gotoApplicatiopage(
                            meetup.application?.userId ?? "",
                            meetup.application!);
                      },
                    )
                  ]),

                  _sectionCard("User Verification", [
                    _infoRow(Icons.person_pin, "User Verified",
                        userVerificationStatus),
                    _infoRow(
                      Icons.link,
                      "Go to User Verification",
                      "",
                      showLink: true,
                      onTap: () {
                        _ver.gotoUserVerificationpage(
                            meetup.application?.userId ??
                                meetup.userVerification?.userId ??
                                "",
                            meetup.userVerification);
                      },
                    ),
                  ]),

                  _sectionCard("Handover Photos & Audit Details", [
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        _buildStatusChip(
                            "Donor Confirmed",
                            meetup.donorConfirmed ? "Done" : "Pending",
                            Icons.volunteer_activism),
                        _buildStatusChip(
                            "Adopter Confirmed",
                            meetup.adopterConfirmed ? "Done" : "Pending",
                            Icons.how_to_reg),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (meetup.securePhoneNumber != null &&
                        meetup.securePhoneNumber!.trim().isNotEmpty)
                      _infoRow(Icons.phone, "Contact Phone",
                          meetup.securePhoneNumber!),
                    if ((meetup.meetupLocation ?? meetup.secureCurrentAddress) !=
                            null &&
                        (meetup.meetupLocation ?? meetup.secureCurrentAddress)!
                            .trim()
                            .isNotEmpty)
                      _infoRow(
                          Icons.location_on,
                          "Verified Meetup Location",
                          (meetup.meetupLocation ??
                                  meetup.secureCurrentAddress)!
                              .trim()),
                    if (meetup.latitude != null &&
                        meetup.longitude != null &&
                        meetup.latitude!.trim().isNotEmpty &&
                        meetup.longitude!.trim().isNotEmpty)
                      _infoRow(Icons.gps_fixed, "GPS Coordinates",
                          "${meetup.latitude}, ${meetup.longitude}"),
                    if (meetup.proofPicUrl != null &&
                        meetup.proofPicUrl!.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const Text(
                        "Handover Proof Photo",
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          color: AdminTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: AppNetworkImage(
                          imageUrl: meetup.proofPicUrl!,
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ] else
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          "No handover proof photo uploaded yet.",
                          style: TextStyle(
                            fontSize: 13.5,
                            color: AdminTheme.textMuted,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    if (meetup.adopterIdFrontUrl != null &&
                        meetup.adopterIdFrontUrl!.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text(
                        "Adopter CNIC Front",
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          color: AdminTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: AppNetworkImage(
                          imageUrl: meetup.adopterIdFrontUrl!,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ],
                    if (meetup.adopterIdBackUrl != null &&
                        meetup.adopterIdBackUrl!.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text(
                        "Adopter CNIC Back",
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                          color: AdminTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: AppNetworkImage(
                          imageUrl: meetup.adopterIdBackUrl!,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ],
                  ]),

                  const SizedBox(height: 24),

                  _buildActionButtons(userVerificationStatus == "Done"),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(bool isHandoverDone) {
    final isSubmitting = _submittingStatus != null;
    final isApproving = _submittingStatus == 'Approved';
    final isRejecting = _submittingStatus == 'Rejected';

    return AdminCard(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!isHandoverDone)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded,
                      size: 16, color: Colors.orange.shade800),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Handover Verification must be Done before approving.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.orange.shade900,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: ElevatedButton.icon(
                  onPressed: (!isHandoverDone || isSubmitting)
                      ? null
                      : () => _submitDecision('Approved'),
                  icon: isApproving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.check_circle_outline_rounded,
                          size: 19),
                  label: Text(
                    isApproving ? 'Approving...' : 'Approve Verification',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade300,
                    disabledForegroundColor: Colors.grey.shade600,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  onPressed: isSubmitting
                      ? null
                      : () => _submitDecision('Rejected'),
                  icon: isRejecting
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.red.shade700,
                          ),
                        )
                      : const Icon(Icons.cancel_outlined, size: 19),
                  label: Text(
                    isRejecting ? 'Rejecting...' : 'Reject',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    backgroundColor: const Color(0xFFFFEBEE),
                    side: BorderSide(color: Colors.red.shade300, width: 1.2),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
