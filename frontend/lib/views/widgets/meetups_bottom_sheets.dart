import 'package:flutter/material.dart';
import 'package:petadoption/helpers/current_location.dart';
import 'package:petadoption/helpers/date_formatter.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/secure_meetup.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/viewModel/message_view_model.dart';
import 'package:petadoption/viewModel/profile_view_model.dart';

void showMeetupsModalSheet(BuildContext context, ProfileViewModel viewModel) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (_, scrollController) {
          final meets = viewModel.meets;
          final isDonor = viewModel.userRole.toLowerCase() == "donor";
          final title =
              isDonor ? "Handover Schedule" : "Meetups & Handover Schedule";

          return Container(
            decoration: const BoxDecoration(
              color: Color(0xFFFAF3E0),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.brown.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.handshake,
                              color: Color(0xFF3E2723), size: 24),
                          const SizedBox(width: 8),
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF3E2723),
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Color(0xFF3E2723)),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: (meets == null || meets.isEmpty)
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.event_busy,
                                  size: 48, color: Colors.brown.shade300),
                              const SizedBox(height: 12),
                              Text(
                                "No scheduled meetups or handovers",
                                style: TextStyle(
                                  fontSize: 15,
                                  color: Colors.brown.shade700,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          itemCount: meets.length,
                          itemBuilder: (_, index) =>
                              _buildMeetupCard(context, viewModel, meets[index]),
                        ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

void showSecureMeetupsModalSheet(
    BuildContext context, ProfileViewModel viewModel) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (_, scrollController) {
          final secureMeets = viewModel.securemeets;

          return Container(
            decoration: const BoxDecoration(
              color: Color(0xFFFAF3E0),
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.brown.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.lock,
                              color: Color(0xFF3E2723), size: 24),
                          SizedBox(width: 8),
                          Text(
                            "Secure Meetups",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF3E2723),
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Color(0xFF3E2723)),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: secureMeets.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.lock_clock,
                                  size: 48, color: Colors.brown.shade300),
                              const SizedBox(height: 12),
                              Text(
                                "No active secure meetups",
                                style: TextStyle(
                                  fontSize: 15,
                                  color: Colors.brown.shade700,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          itemCount: secureMeets.length,
                          itemBuilder: (_, index) => _buildSecureMeetupCard(
                              context, viewModel, secureMeets[index]),
                        ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Widget _buildMeetupCard(
    BuildContext context, ProfileViewModel viewModel, Meetup meet) {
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
            child: const Icon(Icons.handshake, size: 40, color: Colors.blueAccent),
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
                          padding: const EdgeInsets.all(2),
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
                              border: Border.all(color: Colors.purple.shade300),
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildAdminVerification(meet),
                  if (meet.application != null)
                    _buildApplicationStatus(viewModel, meet)
                  else if (['adopter', 'ngo']
                      .contains(viewModel.userRole.toLowerCase()))
                    _buildStatusChip(
                        label: 'Submit application',
                        description: 'Request a review instead of paying',
                        icon: Icons.description_outlined,
                        color: Colors.brown,
                        onTap: () => viewModel.gotoApplication(meet)),
                  const SizedBox(height: 10),
                  _buildPaymentStatus(viewModel, meet),
                  const SizedBox(height: 10),
                  _buildVerificationStatus(context, viewModel, meet),
                  if ((viewModel.userRole.toLowerCase() == 'donor' ||
                          viewModel.userRole.toLowerCase() == 'ngo' ||
                          meet.donorId ==
                              locator<GlobalService>().getuser()?.userId) &&
                      meet.adopterId != null &&
                      meet.adopterId!.trim().isNotEmpty &&
                      meet.petId != null &&
                      meet.petId!.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () =>
                          locator<MessageViewModel>().initiateAndOpenChat(
                        petId: meet.petId!,
                        adopterId: meet.adopterId!,
                        adopterEmail: meet.adopterEmail,
                        petName: meet.petName,
                      ),
                      icon: const Icon(Icons.chat_bubble_outline, size: 16),
                      label: const Text(
                        'Message Adopter',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF3E2723),
                        side: const BorderSide(color: Color(0xFF3E2723)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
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

Widget _buildSecureMeetupCard(
    BuildContext context, ProfileViewModel viewModel, SecureMeetup secureMeetup) {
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

Widget _infoLine(String label, String? value) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            "$label:",
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF5D4037),
              fontSize: 14,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value ?? "Not specified",
            style: const TextStyle(
              color: Color(0xFF3E2723),
              fontSize: 14,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _buildStatusChip({
  Function()? onTap,
  required String label,
  String? description,
  IconData? icon,
  Color? color,
}) {
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: (color ?? Colors.brown).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: (color ?? Colors.brown).withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: color ?? Colors.brown),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              color: color ?? Colors.brown,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          if (description != null) ...[
            const SizedBox(width: 6),
            Text(
              "($description)",
              style: TextStyle(
                color: (color ?? Colors.brown).withValues(alpha: 0.7),
                fontSize: 10,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

Widget _buildApplicationStatus(ProfileViewModel viewModel, Meetup meetup) {
  final status = (meetup.application?.verificationStatus ?? "").toLowerCase();

  if (status == "rejected") {
    return _buildStatusChip(
      onTap: () {
        viewModel.gotoApplication(meetup);
      },
      label: "Application: Rejected",
      color: Colors.red,
      icon: Icons.cancel_outlined,
    );
  }

  if (status == "pending") {
    return _buildStatusChip(
      onTap: () {
        viewModel.gotoApplication(meetup);
      },
      label: "Application: Pending Review",
      color: Colors.orange,
      icon: Icons.hourglass_top_outlined,
    );
  }

  if (status == "verified" || status == "approved") {
    return _buildStatusChip(
      onTap: () {
        viewModel.gotoApplication(meetup);
      },
      label: "Application: Approved",
      color: Colors.green,
      icon: Icons.check_circle_outline,
    );
  }

  return const SizedBox.shrink();
}

bool _isPaymentVerified(Meetup meet) {
  if (meet.isFreeAdoption) return true;
  final status =
      (meet.verificationmeetup?.paymentStatus ?? meet.paymentStatus ?? "")
          .toLowerCase();
  return status == 'verified' || status == 'paid' || status == 'waived';
}

Widget _buildVerificationStatus(
    BuildContext context, ProfileViewModel viewModel, Meetup meet) {
  final status = (meet.userVerification?.verificationStatus ??
          meet.adopterVerificationStatus ??
          "")
      .toLowerCase();

  if (status == "verified") {
    return _buildStatusChip(
      onTap: () {
        viewModel.gotoVerifyPage(meet);
      },
      label: "Identity: Verified",
      color: Colors.green,
      icon: Icons.verified_user,
    );
  }

  if (status == "pending") {
    return _buildStatusChip(
      onTap: () {
        viewModel.gotoVerifyPage(meet);
      },
      label: "Identity: Pending Review",
      color: Colors.orange,
      icon: Icons.hourglass_top,
    );
  }

  if (status == "rejected") {
    return _buildStatusChip(
      onTap: () {
        viewModel.gotoVerifyPage(meet);
      },
      label: "Identity: Rejected",
      color: Colors.red,
      icon: Icons.gpp_bad,
    );
  }

  return _buildStatusChip(
    onTap: () {
      if (_isPaymentVerified(meet) ||
          (meet.application != null &&
              meet.application?.verificationStatus.toString().toLowerCase() ==
                  "verified")) {
        viewModel.gotoVerifyPage(meet);
      } else {
        locator<IDialogService>().showBeautifulToast("Please Pay Payment To Verify");
      }
    },
    label: "Verify Identity for Handover",
    color: Colors.brown,
    icon: Icons.shield_outlined,
  );
}

Widget _buildPaymentStatus(ProfileViewModel viewModel, Meetup meetup) {
  if (meetup.isFreeAdoption) {
    return _buildStatusChip(
      label: "Free Adoption • No Payment Required",
      color: Colors.green,
      icon: Icons.check_circle,
    );
  }

  if (_isPaymentVerified(meetup)) {
    return _buildStatusChip(
      onTap: () {
        viewModel.gotoPaymentPage(meetup);
      },
      label: "Payment Verified",
      color: Colors.green,
      icon: Icons.check_circle,
    );
  }

  return _buildStatusChip(
    onTap: () {
      viewModel.gotoPaymentPage(meetup);
    },
    label: "Payment request / transfer",
    color: Colors.blueGrey,
    icon: Icons.payment,
  );
}

Widget _buildAdminVerification(Meetup meetup) {
  if (meetup.verificationmeetup?.adopterVerificationStatus != null) {
    switch (meetup.verificationmeetup!.adopterVerificationStatus!
        .toLowerCase()) {
      case 'rejected':
        return _buildStatusChip(
          label: 'Admin Handover: Rejected',
          color: Colors.red,
          icon: Icons.cancel,
        );
      case 'pending':
        return _buildStatusChip(
          label: 'Admin Handover: Pending Review',
          color: Colors.orange,
          icon: Icons.hourglass_top,
        );
      case 'approved':
      case 'verified':
        return _buildStatusChip(
          label: 'Admin Handover: Verified',
          color: Colors.green,
          icon: Icons.verified,
        );
    }
  }
  return const SizedBox.shrink();
}
