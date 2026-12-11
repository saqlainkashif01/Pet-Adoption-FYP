import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:petadoption/views/widgets/listing_location_map_picker.dart';
import 'package:petadoption/helpers/current_location.dart';
import 'package:petadoption/helpers/date_formatter.dart';
import 'package:petadoption/helpers/identity_verification_helper.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/response_models/meetup.dart';
import 'package:petadoption/models/response_models/secure_meetup.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/dialog_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/message_view_model.dart';
import 'package:petadoption/viewModel/profile_view_model.dart';
import 'package:provider/provider.dart';

const Color _warmCream = Color(0xFFFAF6F0);
const Color _espressoBrown = Color(0xFF3D1B00);
const Color _warmAmber = Color(0xFFE67E00);

const List<Map<String, String>> _venueTypeOptions = [
  {'value': 'vet_clinic', 'label': 'Vet Clinic'},
  {'value': 'shelter', 'label': 'Shelter / NGO'},
  {'value': 'public_place', 'label': 'Public Park / Safe Spot'},
  {'value': 'home_visit', 'label': 'Home Visit'},
];

String _venueTypeLabel(String? raw) {
  switch ((raw ?? '').toLowerCase()) {
    case 'vet_clinic':
      return 'Vet Clinic';
    case 'shelter':
      return 'Shelter / NGO';
    case 'public_place':
      return 'Public Park / Safe Spot';
    case 'home_visit':
      return 'Home Visit';
    default:
      return raw ?? '';
  }
}

void showMeetupsModalSheet(BuildContext context, ProfileViewModel viewModel) {
  final isDonorOrNgo = ['donor', 'ngo'].contains(viewModel.userRole.toLowerCase());
  if (isDonorOrNgo) {
    viewModel.loadApprovedApplicationsForMeetup();
  }

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return ChangeNotifierProvider<ProfileViewModel>.value(
        value: viewModel,
        child: Consumer<ProfileViewModel>(
          builder: (ctx, vm, _) {
            return DraggableScrollableSheet(
              initialChildSize: 0.78,
              minChildSize: 0.45,
              maxChildSize: 0.95,
              builder: (_, scrollController) {
                final meets = vm.meets;
                final isDonor =
                    ['donor', 'ngo'].contains(vm.userRole.toLowerCase());
                final title = isDonor
                    ? "Handover Schedule"
                    : "Meetups & Handover Schedule";
                final canSchedule = vm.approvedApplicationsForMeetup.isNotEmpty;

                return Container(
                  decoration: const BoxDecoration(
                    color: _warmCream,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(24)),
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
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  const Icon(Icons.handshake,
                                      color: _espressoBrown, size: 24),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      title,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: _espressoBrown,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (canSchedule)
                              ElevatedButton.icon(
                                onPressed: () {
                                  showScheduleMeetupSheet(
                                    context,
                                    approvedApplications:
                                        vm.approvedApplicationsForMeetup,
                                    existingMeetups: vm.meets ?? const [],
                                    onSuccess: () async {
                                      await vm.getMeetupByUserId();
                                      await vm
                                          .loadApprovedApplicationsForMeetup();
                                    },
                                  );
                                },
                                icon: const Icon(Icons.event_available,
                                    size: 16),
                                label: const Text(
                                  'Schedule Meetup',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _warmAmber,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            IconButton(
                              icon: const Icon(Icons.close,
                                  color: _espressoBrown),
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
                                itemBuilder: (_, index) => _buildMeetupCard(
                                    context, vm, meets[index]),
                              ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      );
    },
  );
}

Future<void> showSingleMeetupHandoverSheet(
  BuildContext context,
  ProfileViewModel viewModel,
  Meetup meetup, {
  VoidCallback? onUpdated,
}) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return ChangeNotifierProvider<ProfileViewModel>.value(
        value: viewModel,
        child: Consumer<ProfileViewModel>(
          builder: (ctx, vm, _) {
            final targetId = (meetup.meetupId ?? '').trim();
            final liveMeetup = (vm.meets ?? const <Meetup>[]).firstWhere(
              (m) => (m.meetupId ?? '').trim() == targetId && targetId.isNotEmpty,
              orElse: () => meetup,
            );
            return DraggableScrollableSheet(
              initialChildSize: 0.78,
              minChildSize: 0.45,
              maxChildSize: 0.95,
              builder: (_, scrollController) {
                return Container(
                  decoration: const BoxDecoration(
                    color: _warmCream,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(24)),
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
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 8),
                        child: Row(
                          children: [
                            const Icon(Icons.handshake_outlined,
                                color: _espressoBrown, size: 22),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${liveMeetup.petName ?? 'Pet'} • Meetup & Handover',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: _espressoBrown,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close,
                                  color: _espressoBrown),
                              onPressed: () => Navigator.pop(sheetContext),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          children: [
                            _buildMeetupCard(context, vm, liveMeetup),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      );
    },
  );
  onUpdated?.call();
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
  final currentUserId =
      locator<GlobalService>().getuser()?.userId.toString().trim() ?? '';
  final isSentByMe = currentUserId.isNotEmpty &&
      meet.adopterId?.toString().trim() == currentUserId;
  final isReceivedForMyPet = !isSentByMe &&
      currentUserId.isNotEmpty &&
      (meet.donorId?.toString().trim() == currentUserId ||
          meet.userId?.toString().trim() == currentUserId);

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
                        if (!meet.isFreeAdoption && !_isPaymentVerified(meet)) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3E0),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: const Color(0xFFD84315)
                                .withValues(alpha: 0.45)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.payments_outlined,
                              color: Color(0xFFD84315), size: 18),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Awaiting Payment Confirmation — Care fee payment must be confirmed before this pet can be marked as Adopted.',
                              style: TextStyle(
                                color: Color(0xFFD84315),
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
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
              if (meet.venueType != null && meet.venueType!.isNotEmpty)
                _infoLine("Venue", _venueTypeLabel(meet.venueType)),
              _infoLine("Time", formatMeetupDateTime(meet.time)),
              if (meet.notes != null && meet.notes!.trim().isNotEmpty)
                _infoLine("Notes", meet.notes!.trim()),
              _infoLine("Adopter", meet.adopterName ?? meet.adopterEmail),
              _infoLine("Donor", meet.donorName ?? meet.donorEmail),
              const SizedBox(height: 4),
              _buildMeetupHandshakeStatusPill(meet),
              _buildAdoptionCompletionBadge(meet),
              if (!_isAdoptionFinalized(meet) &&
                  !meet.isFreeAdoption &&
                  !_isPaymentVerified(meet))
                _buildStatusChip(
                  label: 'Payment Required Before Handover',
                  color: const Color(0xFFD84315),
                  icon: Icons.payments_outlined,
                ),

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

              // ---------- Two-Party Handshake Actions ----------
              _buildTwoPartyActionSection(context, viewModel, meet),

              // ---------- Application & Payment Status ----------
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (meet.application != null)
                    _buildApplicationStatus(viewModel, meet),
                  if (!meet.isFreeAdoption) ...[
                    const SizedBox(height: 10),
                    _buildPaymentStatus(viewModel, meet),
                  ],
                  const SizedBox(height: 10),
                  _buildVerificationStatus(context, viewModel, meet),
                  if (isReceivedForMyPet &&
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
                  if (!meet.isFreeAdoption && !_isPaymentVerified(meet)) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3E0),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: const Color(0xFFD84315)
                                .withValues(alpha: 0.45)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.payments_outlined,
                              color: Color(0xFFD84315), size: 18),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Awaiting Payment Confirmation — Care fee payment must be confirmed before this pet can be marked as Adopted.',
                              style: TextStyle(
                                color: Color(0xFFD84315),
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: () {
                      final existingSecure = viewModel.securemeets.firstWhere(
                        (s) => s.meetupId == meet.meetupId,
                        orElse: () => SecureMeetup(
                          meetupId: meet.meetupId,
                          approval: 'Pending',
                          location: meet.location,
                          latitude: meet.latitude,
                          longitude: meet.longitude,
                          time: meet.time,
                        )..meetupinfo = meet,
                      );
                      existingSecure.meetupinfo ??= meet;
                      viewModel.gotoEditSecure(existingSecure);
                    },
                    icon: const Icon(Icons.verified_user_outlined,
                        size: 18, color: Colors.white),
                    label: const Text(
                      'Open Secure Meetup / Handover',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _warmAmber,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  if (!meet.isCompleted) ...[
                    if (isReceivedForMyPet ||
                        viewModel.userRole.toLowerCase() == 'admin') ...[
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

        // ---------- DUAL-PARTY CONFIRMATION BADGES ----------
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _handoverMiniBadge('Donor Confirmed', secureMeetup.donorConfirmed),
            _handoverMiniBadge(
                'Adopter Confirmed', secureMeetup.adopterConfirmed),
          ],
        ),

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

Widget _handoverMiniBadge(String label, bool done) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: done ? Colors.green.shade50 : Colors.orange.shade50,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: done ? Colors.green.shade300 : Colors.orange.shade300,
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          done ? Icons.check_circle : Icons.hourglass_bottom,
          size: 13,
          color: done ? Colors.green.shade700 : Colors.orange.shade800,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: done ? Colors.green.shade900 : Colors.orange.shade900,
          ),
        ),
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
          .toLowerCase()
          .trim();
  return status == 'verified' ||
      status == 'paid' ||
      status == 'approved' ||
      status == 'completed' ||
      status == 'waived';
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

  return const SizedBox.shrink();
}

Widget _buildPaymentStatus(ProfileViewModel viewModel, Meetup meetup) {
  if (meetup.isFreeAdoption || (meetup.petAdoptionFeePkr ?? 0) <= 0) {
    return const SizedBox.shrink();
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
    label: "Awaiting Payment Confirmation",
    description: "Tap to submit or review care fee payment",
    color: const Color(0xFFD84315),
    icon: Icons.payments_outlined,
  );
}

bool _isAdoptionFinalized(Meetup meet) {
  final appStatus =
      (meet.application?.adoptionStatus ?? '').trim().toLowerCase();
  final petStatus = (meet.petStatus ?? '').trim().toLowerCase();
  final meetStatus = (meet.status ?? '').trim().toLowerCase();
  return meet.isCompleted ||
      appStatus == 'completed' ||
      petStatus == 'adopted' ||
      meet.petIsAdopted == true ||
      meetStatus == 'completed';
}

Widget _buildAdoptionCompletionBadge(Meetup meet) {
  if (_isAdoptionFinalized(meet)) {
    return _buildStatusChip(
      label: 'Adopted & Completed',
      color: Colors.green.shade700,
      icon: Icons.verified,
    );
  }

  return _buildStatusChip(
    label: 'Adoption: In Progress',
    color: Colors.blueGrey.shade600,
    icon: Icons.pets_outlined,
  );
}

Widget _buildMeetupHandshakeStatusPill(Meetup meet) {
  final raw = (meet.status ?? '').trim().toLowerCase();
  String label;
  Color color;
  IconData icon;

  if (_isAdoptionFinalized(meet)) {
    label = 'Secure Meetup Completed';
    color = Colors.green.shade700;
    icon = Icons.verified_user;
  } else if (raw == 'scheduled' ||
      (meet.isAcceptedByDonor == true && meet.isAcceptedByAdopter == true)) {
    label = 'Scheduled • Confirmed by Both Parties';
    color = Colors.green.shade700;
    icon = Icons.event_available;
  } else if (raw == 'reschedule_requested') {
    label = 'Reschedule Requested';
    color = _warmAmber;
    icon = Icons.update;
  } else if (raw == 'declined') {
    label = 'Declined by Adopter';
    color = Colors.red.shade700;
    icon = Icons.event_busy;
  } else {
    label = 'Proposed • Awaiting Adopter Response';
    color = _warmAmber;
    icon = Icons.schedule_send;
  }

  return Padding(
    padding: const EdgeInsets.only(top: 4),
    child: _buildStatusChip(
      label: label,
      color: color,
      icon: icon,
    ),
  );
}

Widget _buildTwoPartyActionSection(
    BuildContext context, ProfileViewModel viewModel, Meetup meet) {
  if (meet.isCompleted || meet.meetupId == null) return const SizedBox.shrink();

  final currentUserId =
      locator<GlobalService>().getuser()?.userId.toString().trim() ?? '';
  final isAdopter = currentUserId.isNotEmpty &&
      (meet.adopterId?.toString().trim() == currentUserId);
  final isDonor = currentUserId.isNotEmpty &&
      (meet.donorId?.toString().trim() == currentUserId);
  final status = (meet.status ?? '').trim().toLowerCase();

  // 1. Adopter action card when meetup is in 'proposed' state
  if (isAdopter &&
      (status == 'proposed' ||
          (status.isEmpty &&
              meet.isAcceptedByDonor == true &&
              meet.isAcceptedByAdopter != true))) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _warmCream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _warmAmber.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.mail_outline, color: _espressoBrown, size: 18),
              SizedBox(width: 6),
              Text(
                'Meetup Invite Received',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                  color: _espressoBrown,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${_venueTypeLabel(meet.venueType).isNotEmpty ? "${_venueTypeLabel(meet.venueType)} • " : ""}${meet.location ?? ""}',
            style: const TextStyle(fontSize: 12.5, color: _espressoBrown),
          ),
          const SizedBox(height: 2),
          Text(
            formatMeetupDateTime(meet.time),
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: _warmAmber,
            ),
          ),
          if (meet.notes != null && meet.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Note: ${meet.notes!.trim()}',
              style: TextStyle(fontSize: 12, color: Colors.brown.shade700),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: () => viewModel.respondToMeetup(
                  meet.meetupId!,
                  action: 'accept',
                ),
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: const Text('Accept Meetup',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _showRequestNewTimeDialog(
                  context,
                  onSubmit: (isoTime, note) => viewModel.respondToMeetup(
                    meet.meetupId!,
                    action: 'reschedule',
                    proposedTime: isoTime,
                    rescheduleNote: note,
                  ),
                ),
                icon: const Icon(Icons.schedule, size: 16),
                label: const Text('Request New Time',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _espressoBrown,
                  side: const BorderSide(color: _espressoBrown),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Decline Meetup'),
                      content: const Text(
                        'Decline this proposed meetup slot? Your approved application will remain intact so the donor can propose another time.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                        ElevatedButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red.shade700,
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Decline'),
                        ),
                      ],
                    ),
                  );
                  if (confirm == true) {
                    await viewModel.respondToMeetup(
                      meet.meetupId!,
                      action: 'decline',
                    );
                  }
                },
                icon: const Icon(Icons.close, size: 16),
                label: const Text('Decline',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade400),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 2. Donor action banner when adopter requested a reschedule
  if (isDonor && status == 'reschedule_requested') {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _warmCream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _warmAmber),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.update, color: _warmAmber, size: 18),
              SizedBox(width: 6),
              Text(
                'Adopter Requested a New Time',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                  color: _espressoBrown,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (meet.proposedTime != null && meet.proposedTime!.isNotEmpty)
            Text(
              'Requested Time: ${formatMeetupDateTime(meet.proposedTime)}',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: _warmAmber,
              ),
            ),
          if (meet.rescheduleNote != null &&
              meet.rescheduleNote!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Reason: ${meet.rescheduleNote!.trim()}',
              style: TextStyle(fontSize: 12, color: Colors.brown.shade800),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: () => viewModel.respondToMeetup(
                  meet.meetupId!,
                  action: 'approve_reschedule',
                ),
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: const Text('Approve New Time',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => showScheduleMeetupSheet(
                  context,
                  existingMeetup: meet,
                  onSuccess: () async {
                    await viewModel.getMeetupByUserId();
                  },
                ),
                icon: const Icon(Icons.edit_calendar, size: 16),
                label: const Text('Edit Schedule',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _espressoBrown,
                  side: const BorderSide(color: _espressoBrown),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  return const SizedBox.shrink();
}

Future<void> _showRequestNewTimeDialog(
  BuildContext context, {
  required Future<bool> Function(String isoTime, String? note) onSubmit,
}) async {
  DateTime? pickedDateTime;
  final noteController = TextEditingController();

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            backgroundColor: _warmCream,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Text(
              'Request New Meetup Time',
              style: TextStyle(
                  color: _espressoBrown, fontWeight: FontWeight.bold),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final now = DateTime.now();
                    final date = await showDatePicker(
                      context: dialogCtx,
                      initialDate: now.add(const Duration(days: 1)),
                      firstDate: now,
                      lastDate: now.add(const Duration(days: 365)),
                    );
                    if (date == null || !dialogCtx.mounted) return;
                    final time = await showTimePicker(
                      context: dialogCtx,
                      initialTime: const TimeOfDay(hour: 14, minute: 0),
                    );
                    if (time == null) return;
                    final combined = DateTime(
                        date.year, date.month, date.day, time.hour, time.minute);
                    if (!combined.isAfter(DateTime.now())) {
                      locator<IDialogService>().showBeautifulToast(
                          'Please choose a date and time in the future.');
                      return;
                    }
                    setDialogState(() => pickedDateTime = combined);
                  },
                  icon: const Icon(Icons.calendar_today, color: _warmAmber),
                  label: Text(
                    pickedDateTime == null
                        ? 'Select Future Date & Time *'
                        : DateFormat('d MMM yyyy, h:mm a')
                            .format(pickedDateTime!),
                    style: const TextStyle(color: _espressoBrown),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Reason / Preferred Window (Optional)',
                    hintText: 'e.g., Available after 5 PM on Saturday',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel',
                    style: TextStyle(color: _espressoBrown)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _warmAmber,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  if (pickedDateTime == null ||
                      !pickedDateTime!.isAfter(DateTime.now())) {
                    locator<IDialogService>().showBeautifulToast(
                        'Please select a future date and time.');
                    return;
                  }
                  Navigator.pop(ctx);
                  await onSubmit(
                    pickedDateTime!.toIso8601String(),
                    noteController.text.trim(),
                  );
                },
                child: const Text('Send Request'),
              ),
            ],
          );
        },
      );
    },
  );
  noteController.dispose();
}

Future<void> showScheduleMeetupSheet(
  BuildContext context, {
  List<Map<String, dynamic>> approvedApplications = const [],
  List<Meetup> existingMeetups = const [],
  Map<String, dynamic>? initialApplication,
  Meetup? existingMeetup,
  VoidCallback? onSuccess,
}) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      return _ScheduleMeetupSheet(
        approvedApplications: approvedApplications,
        existingMeetups: existingMeetups,
        initialApplication: initialApplication,
        existingMeetup: existingMeetup,
        onSuccess: onSuccess,
      );
    },
  );
}

class _ScheduleMeetupSheet extends StatefulWidget {
  final List<Map<String, dynamic>> approvedApplications;
  final List<Meetup> existingMeetups;
  final Map<String, dynamic>? initialApplication;
  final Meetup? existingMeetup;
  final VoidCallback? onSuccess;

  const _ScheduleMeetupSheet({
    this.approvedApplications = const [],
    this.existingMeetups = const [],
    this.initialApplication,
    this.existingMeetup,
    this.onSuccess,
  });

  @override
  State<_ScheduleMeetupSheet> createState() => _ScheduleMeetupSheetState();
}

class _ScheduleMeetupSheetState extends State<_ScheduleMeetupSheet> {
  final _formKey = GlobalKey<FormState>();
  final _locationController = TextEditingController();
  final _notesController = TextEditingController();

  late final List<Map<String, dynamic>> _filteredApprovedApplications;
  Map<String, dynamic>? _selectedApp;
  String _venueType = 'public_place';
  DateTime? _selectedDateTime;
  String? _latitude;
  String? _longitude;
  bool _submitting = false;

  static const Set<String> _blockingStatuses = {
    'proposed',
    'scheduled',
    'reschedule_requested',
    'completed',
  };

  bool _hasActiveOrCompletedMeetup(Map<String, dynamic> app) {
    final activeCount =
        int.tryParse(app['active_meetup_count']?.toString() ?? '0') ?? 0;
    if (activeCount > 0) return true;

    final petId = app['pet_id']?.toString().trim() ?? '';
    final adopterId = app['adopter_id']?.toString().trim() ?? '';
    if (petId.isEmpty || adopterId.isEmpty) return false;

    for (final m in widget.existingMeetups) {
      final mPetId = m.petId?.toString().trim() ?? '';
      final mAdopterId = m.adopterId?.toString().trim() ?? '';
      final mStatus = (m.status ?? 'proposed').toLowerCase().trim();
      if (mPetId == petId &&
          mAdopterId == adopterId &&
          _blockingStatuses.contains(mStatus)) {
        return true;
      }
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _filteredApprovedApplications = widget.approvedApplications
        .where((app) => !_hasActiveOrCompletedMeetup(app))
        .toList();

    if (widget.initialApplication != null) {
      _selectedApp = widget.initialApplication;
    } else if (_filteredApprovedApplications.isNotEmpty) {
      _selectedApp = _filteredApprovedApplications.first;
    }

    if (widget.existingMeetup != null) {
      final m = widget.existingMeetup!;
      _locationController.text = m.location ?? '';
      _latitude = m.latitude;
      _longitude = m.longitude;
      _venueType = (m.venueType != null && m.venueType!.isNotEmpty)
          ? m.venueType!
          : 'public_place';
      _notesController.text = m.notes ?? '';
      final parsed = m.time != null ? DateTime.tryParse(m.time!) : null;
      if (parsed != null && parsed.toLocal().isAfter(DateTime.now())) {
        _selectedDateTime = parsed.toLocal();
      }
    }
  }

  @override
  void dispose() {
    _locationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickFutureDateTime() async {
    final now = DateTime.now();
    final initialDate = (_selectedDateTime != null &&
            _selectedDateTime!.isAfter(now))
        ? _selectedDateTime!
        : now.add(const Duration(days: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: _selectedDateTime != null
          ? TimeOfDay.fromDateTime(_selectedDateTime!)
          : const TimeOfDay(hour: 12, minute: 0),
    );
    if (time == null || !mounted) return;

    final combined =
        DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (!combined.isAfter(DateTime.now())) {
      locator<IDialogService>()
          .showBeautifulToast('Meetup date and time must be in the future.');
      return;
    }
    setState(() => _selectedDateTime = combined);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDateTime == null ||
        !_selectedDateTime!.isAfter(DateTime.now())) {
      locator<IDialogService>()
          .showBeautifulToast('Meetup date and time must be in the future.');
      return;
    }

    final currentUser = locator<GlobalService>().getuser();
    final currentUserId = currentUser?.userId.toString() ?? '';

    if (widget.existingMeetup == null) {
      final verified = await IdentityVerificationHelper.checkDonorMeetupGate(
        userId: currentUserId,
        apiService: locator<IAPIService>(),
        dialogService: locator<IDialogService>(),
        navigationService: locator<NavigationService>(),
        userData: currentUser,
      );
      if (!verified) return;
    }

    setState(() => _submitting = true);
    try {
      final api = locator<IAPIService>();
      final dialog = locator<IDialogService>();

      if (widget.existingMeetup != null &&
          widget.existingMeetup!.meetupId != null) {
        final m = widget.existingMeetup!;
        final updated = Meetup(
          meetupId: m.meetupId,
          petId: m.petId,
          location: _locationController.text.trim(),
          latitude: _latitude,
          longitude: _longitude,
          time: _selectedDateTime!.toUtc().toIso8601String(),
          venueType: _venueType,
          notes: _notesController.text.trim(),
          isAcceptedByDonor: true,
          isAcceptedByAdopter: false,
        );
        final res = await api.updateMeetup(updated);
        if (res.errorCode == 'PA0004') {
          if (!mounted) return;
          Navigator.pop(context);
          dialog.showBeautifulToast('Meetup schedule updated!');
          widget.onSuccess?.call();
        } else {
          await dialog.showApiError(res.data);
        }
      } else {
        final app = _selectedApp;
        if (app == null) {
          dialog.showBeautifulToast('Please select an approved application.');
          return;
        }
        final newMeetup = Meetup(
          petId: app['pet_id']?.toString(),
          donorId: (app['donor_id'] ?? currentUserId).toString(),
          adopterId: app['adopter_id']?.toString(),
          location: _locationController.text.trim(),
          latitude: _latitude,
          longitude: _longitude,
          time: _selectedDateTime!.toUtc().toIso8601String(),
          venueType: _venueType,
          notes: _notesController.text.trim(),
          isAcceptedByDonor: true,
          isAcceptedByAdopter: false,
          addVerification: 'Pending',
        );
        final res = await api.addMeetup(newMeetup);
        if (res.errorCode == 'PA0004') {
          if (!mounted) return;
          Navigator.pop(context);
          dialog.showBeautifulToast('Meetup invite sent to adopter!');
          widget.onSuccess?.call();
        } else {
          await dialog.showApiError(res.data);
        }
      }
    } catch (e) {
      locator<IDialogService>()
          .showBeautifulToast('Could not schedule meetup: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existingMeetup != null;
    final app = _selectedApp;
    final petName =
        isEdit ? (widget.existingMeetup!.petName ?? 'Pet') : (app?['pet_name']?.toString() ?? 'Pet');
    final petImage =
        isEdit ? widget.existingMeetup!.petImage : app?['pet_image']?.toString();
    final adopterName = isEdit
        ? (widget.existingMeetup!.adopterName ??
            widget.existingMeetup!.adopterEmail ??
            'Adopter')
        : (app?['adopter_name']?.toString() ?? 'Approved Adopter');
    final adopterRole = (isEdit
            ? widget.existingMeetup!.adopterRole
            : app?['adopter_role'])
        ?.toString()
        .toLowerCase();
    final isNgoAdopter = adopterRole == 'ngo';
    final isVerified = isNgoAdopter ||
        app?['is_kyc_verified'] == true ||
        ['verified', 'approved', 'valid', 'done'].contains(
            (widget.existingMeetup?.adopterVerificationStatus ?? '')
                .toLowerCase());
    final trustStatus = (isEdit
            ? widget.existingMeetup!.adopterTrustStatus
            : app?['adopter_trust_status'])
        ?.toString()
        .toLowerCase();
    final isFree = isEdit
        ? widget.existingMeetup!.isFreeAdoption
        : (app?['pet_is_free'] == true ||
            app?['pet_is_free'] == 1 ||
            (num.tryParse(app?['pet_adoption_fee_pkr']?.toString() ?? '0') ?? 0) <=
                0);
    final feePkr = isEdit
        ? (widget.existingMeetup!.petAdoptionFeePkr ?? 0)
        : (num.tryParse(app?['pet_adoption_fee_pkr']?.toString() ?? '0')?.toInt() ??
            0);

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.96,
      builder: (_, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: _warmCream,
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
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.event_available,
                            color: _espressoBrown, size: 24),
                        const SizedBox(width: 8),
                        Text(
                          isEdit ? 'Edit Meetup Schedule' : 'Schedule Meetup',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: _espressoBrown,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: _espressoBrown),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: (!isEdit &&
                        widget.initialApplication == null &&
                        _filteredApprovedApplications.isEmpty)
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: _warmAmber.withValues(alpha: 0.14),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.event_available_rounded,
                                  size: 42,
                                  color: _warmAmber,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'All approved applications already have an active meetup scheduled.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: _espressoBrown,
                                ),
                              ),
                              const SizedBox(height: 18),
                              OutlinedButton(
                                onPressed: () => Navigator.pop(context),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: _espressoBrown,
                                  side: const BorderSide(color: _espressoBrown),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                  controller: scrollController,
                  padding: EdgeInsets.fromLTRB(
                    20,
                    16,
                    20,
                    MediaQuery.of(context).viewInsets.bottom + 24,
                  ),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!isEdit &&
                            widget.initialApplication == null &&
                            _filteredApprovedApplications.isNotEmpty) ...[
                          const Text(
                            'Approved Application',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: _espressoBrown,
                            ),
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<Map<String, dynamic>>(
                            value: _selectedApp,
                            isExpanded: true,
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                            ),
                            items: _filteredApprovedApplications.map((a) {
                              final pName = a['pet_name']?.toString() ?? 'Pet';
                              final aName =
                                  a['adopter_name']?.toString() ?? 'Adopter';
                              return DropdownMenuItem<Map<String, dynamic>>(
                                value: a,
                                child: Text(
                                  '$pName • $aName',
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      const TextStyle(color: _espressoBrown),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedApp = val);
                              }
                            },
                          ),
                          const SizedBox(height: 16),
                        ],

                        // Locked Context Header Card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _warmAmber.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: (petImage != null &&
                                            petImage.startsWith('http'))
                                        ? Image.network(
                                            petImage,
                                            width: 56,
                                            height: 56,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                _petFallbackAvatar(),
                                          )
                                        : _petFallbackAvatar(),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          petName,
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.bold,
                                            color: _espressoBrown,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Adopter: $adopterName',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.brown.shade700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  _contextBadge(
                                    icon: isVerified
                                        ? Icons.verified_user
                                        : Icons.shield_outlined,
                                    label: isNgoAdopter
                                        ? 'Verified NGO'
                                        : (isVerified
                                            ? 'Identity Verified'
                                            : 'Approved Applicant'),
                                    color: isVerified
                                        ? Colors.green.shade700
                                        : _espressoBrown,
                                  ),
                                  if (trustStatus == 'less_trusted')
                                    _contextBadge(
                                      icon: Icons.warning_amber_rounded,
                                      label: 'Less Trusted',
                                      color: _warmAmber,
                                    ),
                                  if (!isFree && feePkr > 0)
                                    _contextBadge(
                                      icon: Icons.payments_outlined,
                                      label: 'Care Fee: PKR $feePkr',
                                      color: _warmAmber,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Safe Venue Selector
                        const Text(
                          'Safe Venue Type',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: _espressoBrown,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _venueTypeOptions.map((opt) {
                            final selected = _venueType == opt['value'];
                            return ChoiceChip(
                              label: Text(opt['label']!),
                              selected: selected,
                              selectedColor: _warmAmber,
                              backgroundColor: Colors.white,
                              labelStyle: TextStyle(
                                color: selected ? Colors.white : _espressoBrown,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                              side: BorderSide(
                                color: selected
                                    ? _warmAmber
                                    : Colors.brown.shade200,
                              ),
                              onSelected: (_) {
                                setState(() => _venueType = opt['value']!);
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),

                        // Map Location Picker / Address
                        ListingLocationMapPicker(
                          title: 'Meetup Location & Map Pin',
                          searchLabel: 'Meetup Area / Landmark',
                          searchHint: 'Pick on map or enter venue address',
                          initialLatitude: double.tryParse(_latitude ?? ''),
                          initialLongitude: double.tryParse(_longitude ?? ''),
                          initialLabel: _locationController.text.trim().isNotEmpty
                              ? _locationController.text.trim()
                              : null,
                          validateNonEmpty: true,
                          emptyValidationMessage:
                              'Please enter or pick a meetup location',
                          onLocationChanged: (lat, lng, label) {
                            _latitude = lat.toString();
                            _longitude = lng.toString();
                            _locationController.text = label;
                          },
                        ),
                        const SizedBox(height: 12),

                        // Future Date & Time Picker
                        const Text(
                          'Date & Time',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: _espressoBrown,
                          ),
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: _pickFutureDateTime,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.grey.shade500),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.calendar_month,
                                    color: _warmAmber),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _selectedDateTime == null
                                        ? 'Select future date & time'
                                        : DateFormat('EEE, d MMM yyyy • h:mm a')
                                            .format(_selectedDateTime!),
                                    style: TextStyle(
                                      color: _selectedDateTime == null
                                          ? Colors.grey.shade600
                                          : _espressoBrown,
                                      fontWeight: _selectedDateTime == null
                                          ? FontWeight.normal
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.arrow_drop_down,
                                    color: _espressoBrown),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Handover Checklist / Note
                        const Text(
                          'Handover Checklist / Note (Optional)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: _espressoBrown,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _notesController,
                          maxLines: 3,
                          maxLength: 500,
                          decoration: InputDecoration(
                            hintText:
                                'e.g., Please bring a pet carrier and original CNIC for handover',
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Primary CTA
                        ElevatedButton.icon(
                          onPressed: _submitting ? null : _submit,
                          icon: _submitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded),
                          label: Text(
                            isEdit
                                ? 'Update Meetup Schedule'
                                : 'Send Meetup Invite to Adopter',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _espressoBrown,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _petFallbackAvatar() {
    return Container(
      width: 56,
      height: 56,
      color: _warmAmber.withValues(alpha: 0.15),
      child: const Icon(Icons.pets, color: _warmAmber, size: 28),
    );
  }

  Widget _contextBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      );
  }
}

void showConfirmMeetupSheet(
  BuildContext context, {
  required Meetup meetup,
  VoidCallback? onResponded,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => _ConfirmMeetupSheet(
      meetup: meetup,
      onResponded: onResponded,
    ),
  );
}

class _ConfirmMeetupSheet extends StatefulWidget {
  final Meetup meetup;
  final VoidCallback? onResponded;

  const _ConfirmMeetupSheet({
    required this.meetup,
    this.onResponded,
  });

  @override
  State<_ConfirmMeetupSheet> createState() => _ConfirmMeetupSheetState();
}

class _ConfirmMeetupSheetState extends State<_ConfirmMeetupSheet> {
  bool _submitting = false;

  Future<bool> _respond(
    String action, {
    String? proposedTime,
    String? rescheduleNote,
  }) async {
    final meetupId = widget.meetup.meetupId;
    if (meetupId == null || meetupId.isEmpty) return false;

    setState(() => _submitting = true);
    final dialog = locator<IDialogService>();
    try {
      final res = await locator<IAPIService>().respondToMeetup(
        meetupId,
        action: action,
        proposedTime: proposedTime,
        rescheduleNote: rescheduleNote,
      );
      if (res.errorCode == 'PA0004') {
        final msg = action == 'accept'
            ? 'Meetup confirmed!'
            : action == 'reschedule'
                ? 'Reschedule request sent to the listing owner.'
                : 'Meetup invite declined.';
        dialog.showBeautifulToast(msg);
        if (mounted) Navigator.of(context).pop();
        widget.onResponded?.call();
        return true;
      } else {
        await dialog.showApiError(res.data);
        return false;
      }
    } catch (e) {
      dialog.showBeautifulToast('Could not update meetup: $e');
      return false;
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final meet = widget.meetup;
    final currentUserId =
        locator<GlobalService>().getuser()?.userId.toString().trim() ?? '';
    final isSentByMe = currentUserId.isNotEmpty &&
        meet.adopterId?.toString().trim() == currentUserId;
    final status = (meet.status ?? 'proposed').trim().toLowerCase();
    final canRespond = isSentByMe &&
        !meet.isCompleted &&
        (status == 'proposed' ||
            (status.isEmpty &&
                meet.isAcceptedByDonor == true &&
                meet.isAcceptedByAdopter != true));

    return Container(
      decoration: const BoxDecoration(
        color: _warmCream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Colors.brown.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Meetup for ${meet.petName ?? 'Pet'}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _espressoBrown,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: _espressoBrown),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const Divider(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _warmAmber.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (meet.venueType != null && meet.venueType!.isNotEmpty)
                    _infoLine('Venue', _venueTypeLabel(meet.venueType)),
                  _infoLine('Location', meet.location ?? 'Not specified'),
                  _infoLine('Date & Time', formatMeetupDateTime(meet.time)),
                  if (meet.notes != null && meet.notes!.trim().isNotEmpty)
                    _infoLine('Notes', meet.notes!.trim()),
                  _infoLine('Status', (meet.status ?? 'proposed').toUpperCase()),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (canRespond) ...[
              ElevatedButton.icon(
                onPressed: _submitting ? null : () => _respond('accept'),
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: const Text(
                  'Accept Meetup',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade700,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _submitting
                          ? null
                          : () => _showRequestNewTimeDialog(
                                context,
                                onSubmit: (isoTime, note) => _respond(
                                  'reschedule',
                                  proposedTime: isoTime,
                                  rescheduleNote: note,
                                ),
                              ),
                      icon: const Icon(Icons.schedule, size: 16),
                      label: const Text(
                        'Request New Time',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _espressoBrown,
                        side: const BorderSide(color: _espressoBrown),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _submitting
                          ? null
                          : () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Decline Meetup'),
                                  content: const Text(
                                    'Decline this proposed meetup slot? Your approved application will remain intact so the listing owner can propose another time.',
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
                                        backgroundColor: Colors.red.shade700,
                                        foregroundColor: Colors.white,
                                      ),
                                      child: const Text('Decline'),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm == true) {
                                await _respond('decline');
                              }
                            },
                      icon: const Icon(Icons.close, size: 16),
                      label: const Text(
                        'Decline',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        side: BorderSide(color: Colors.red.shade400),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.brown.shade200),
                ),
                child: Text(
                  status == 'scheduled'
                      ? 'Meetup confirmed! Both parties have agreed to this schedule.'
                      : status == 'reschedule_requested'
                          ? 'Reschedule requested. Waiting for the listing owner to confirm.'
                          : 'Meetup status: ${status.toUpperCase()}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _espressoBrown,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> showMeetupStatusSheet(
  BuildContext context, {
  Meetup? meetup,
  Map<String, dynamic>? application,
  bool isDonor = false,
  VoidCallback? onUpdated,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => _MeetupStatusSheet(
      parentContext: context,
      meetup: meetup,
      application: application,
      isDonor: isDonor,
      onUpdated: onUpdated,
    ),
  );
}

class _MeetupStatusSheet extends StatefulWidget {
  final BuildContext parentContext;
  final Meetup? meetup;
  final Map<String, dynamic>? application;
  final bool isDonor;
  final VoidCallback? onUpdated;

  const _MeetupStatusSheet({
    required this.parentContext,
    this.meetup,
    this.application,
    this.isDonor = false,
    this.onUpdated,
  });

  @override
  State<_MeetupStatusSheet> createState() => _MeetupStatusSheetState();
}

class _MeetupStatusSheetState extends State<_MeetupStatusSheet> {
  bool _submitting = false;

  String _formatDateAndTime(String? rawTime) {
    if (rawTime == null || rawTime.trim().isEmpty) return 'Time TBD';
    final parsed = DateTime.tryParse(rawTime.trim());
    if (parsed != null) {
      return DateFormat('EEE, MMM d • h:mm a').format(parsed.toLocal());
    }
    return rawTime.trim();
  }

  String _summaryLine(Meetup meet) {
    final dt = _formatDateAndTime(meet.time);
    final loc = (meet.location ?? '').trim().isNotEmpty
        ? meet.location!.trim()
        : 'Location TBD';
    return '$dt • $loc';
  }

  void _showSnackBar(String message, {Color? backgroundColor}) {
    final messenger = ScaffoldMessenger.maybeOf(widget.parentContext) ??
        ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor ?? Colors.green.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<bool> _respond(
    String action, {
    String? proposedTime,
    String? rescheduleNote,
  }) async {
    final meetupId = widget.meetup?.meetupId;
    if (meetupId == null || meetupId.isEmpty) return false;

    setState(() => _submitting = true);
    final dialog = locator<IDialogService>();
    try {
      final res = await locator<IAPIService>().respondToMeetup(
        meetupId,
        action: action,
        proposedTime: proposedTime,
        rescheduleNote: rescheduleNote,
      );
      if (res.errorCode == 'PA0004') {
        final msg = action == 'accept'
            ? 'Meetup confirmed!'
            : action == 'reschedule'
                ? 'New meetup time proposed.'
                : 'Meetup invite declined.';
        if (mounted) Navigator.of(context).pop();
        _showSnackBar(
          msg,
          backgroundColor: action == 'decline'
              ? Colors.orange.shade800
              : Colors.green.shade700,
        );
        widget.onUpdated?.call();
        return true;
      } else {
        await dialog.showApiError(res.data);
        return false;
      }
    } catch (e) {
      dialog.showBeautifulToast('Could not update meetup: $e');
      return false;
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _statusBadge({
    required String label,
    required IconData icon,
    required Color bgColor,
    required Color fgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fgColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fgColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final meet = widget.meetup;
    final rawStatus = (meet?.status ?? '').trim().toLowerCase();
    final isNotScheduled = meet == null ||
        rawStatus == 'not_scheduled' ||
        rawStatus == 'declined' ||
        rawStatus == 'cancelled';
    final isCompleted = meet != null &&
        (meet.isCompleted || rawStatus == 'completed');
    final isConfirmedOrScheduled = meet != null &&
        !isCompleted &&
        (rawStatus == 'scheduled' ||
            rawStatus == 'confirmed' ||
            rawStatus == 'in_progress');
    final isPending = meet != null &&
        !isNotScheduled &&
        !isCompleted &&
        !isConfirmedOrScheduled;

    final currentUserId =
        locator<GlobalService>().getuser()?.userId.toString().trim() ?? '';
    final isAdopterRecipient = meet != null &&
        currentUserId.isNotEmpty &&
        meet.adopterId?.toString().trim() == currentUserId;
    final canRecipientRespond = isPending &&
        isAdopterRecipient &&
        (rawStatus == 'proposed' ||
            rawStatus == 'pending' ||
            (rawStatus.isEmpty &&
                meet.isAcceptedByDonor == true &&
                meet.isAcceptedByAdopter != true));

    final appStatus = (widget.application?['status'] ?? '')
        .toString()
        .toLowerCase()
        .trim();

    return Container(
      decoration: const BoxDecoration(
        color: _warmCream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Colors.brown.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    meet?.petName != null && meet!.petName!.trim().isNotEmpty
                        ? 'Meetup • ${meet.petName!.trim()}'
                        : 'Meetup Status & Confirmation',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: _espressoBrown,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: _espressoBrown),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const Divider(height: 16),
            if (isNotScheduled) ...[
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.brown.shade200),
                ),
                child: Column(
                  children: [
                    Icon(Icons.event_busy_outlined,
                        size: 40, color: Colors.brown.shade400),
                    const SizedBox(height: 10),
                    const Text(
                      'No meetup scheduled yet',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: _espressoBrown,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.isDonor
                          ? 'Propose a meetup time and safe location once the adoption application is approved.'
                          : 'Waiting for the listing owner to propose a meetup time, or check your adoption pipeline.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.brown.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (widget.isDonor &&
                  widget.application != null &&
                  appStatus == 'approved')
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    showScheduleMeetupSheet(
                      widget.parentContext,
                      initialApplication: widget.application,
                      onSuccess: widget.onUpdated,
                    );
                  },
                  icon: const Icon(Icons.event_available, size: 18),
                  label: const Text(
                    'Schedule Meetup',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _warmAmber,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    locator<NavigationService>().pushNamed(
                      Routes.adoptionPipeline,
                      data: null,
                      args: TransitionType.slideRight,
                    );
                  },
                  icon: const Icon(Icons.view_timeline_outlined, size: 18),
                  label: const Text(
                    'View Adoption Pipeline',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _espressoBrown,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
            ] else if (isCompleted) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: _statusBadge(
                  label: 'Meetup & Handover Completed',
                  icon: Icons.verified_rounded,
                  bgColor: Colors.green.shade50,
                  fgColor: Colors.green.shade800,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoLine('Schedule', _summaryLine(meet)),
                    if (meet.venueType != null && meet.venueType!.isNotEmpty)
                      _infoLine('Venue', _venueTypeLabel(meet.venueType)),
                    if (meet.donorName != null &&
                        meet.donorName!.trim().isNotEmpty)
                      _infoLine('Listing Owner', meet.donorName!.trim()),
                    if (meet.adopterName != null &&
                        meet.adopterName!.trim().isNotEmpty)
                      _infoLine('Adopter', meet.adopterName!.trim()),
                    if (meet.notes != null && meet.notes!.trim().isNotEmpty)
                      _infoLine('Notes', meet.notes!.trim()),
                  ],
                ),
              ),
            ] else if (isConfirmedOrScheduled) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: _statusBadge(
                  label: 'Meetup Confirmed',
                  icon: Icons.check_circle,
                  bgColor: Colors.green.shade50,
                  fgColor: Colors.green.shade800,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoLine('Confirmed', _summaryLine(meet)),
                    if (meet.venueType != null && meet.venueType!.isNotEmpty)
                      _infoLine('Venue', _venueTypeLabel(meet.venueType)),
                    if (meet.notes != null && meet.notes!.trim().isNotEmpty)
                      _infoLine('Notes', meet.notes!.trim()),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () async {
                  final vm = locator<ProfileViewModel>();
                  final existingSecure = vm.securemeets.firstWhere(
                    (s) => s.meetupId == meet.meetupId,
                    orElse: () => SecureMeetup(
                      meetupId: meet.meetupId,
                      approval: 'Pending',
                      location: meet.location,
                      latitude: meet.latitude,
                      longitude: meet.longitude,
                      time: meet.time,
                    )..meetupinfo = meet,
                  );
                  existingSecure.meetupinfo ??= meet;
                  Navigator.of(context).pop();
                  await vm.gotoEditSecure(existingSecure);
                  widget.onUpdated?.call();
                },
                icon: const Icon(Icons.verified_user_outlined, size: 18),
                label: const Text(
                  'Proceed to Secure Meetup / Handover',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _warmAmber,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ] else if (isPending) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: _statusBadge(
                  label: rawStatus == 'reschedule_requested'
                      ? 'Reschedule Requested'
                      : 'Meetup Pending Confirmation',
                  icon: Icons.schedule,
                  bgColor: Colors.orange.shade50,
                  fgColor: Colors.orange.shade900,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _warmAmber.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoLine('Proposed', _summaryLine(meet)),
                    _infoLine(
                      'Proposed By',
                      rawStatus == 'reschedule_requested'
                          ? (meet.adopterName?.trim().isNotEmpty == true
                              ? meet.adopterName!.trim()
                              : 'Adopter')
                          : (meet.donorName?.trim().isNotEmpty == true
                              ? meet.donorName!.trim()
                              : 'Listing Owner'),
                    ),
                    if (meet.venueType != null && meet.venueType!.isNotEmpty)
                      _infoLine('Venue', _venueTypeLabel(meet.venueType)),
                    if (meet.notes != null && meet.notes!.trim().isNotEmpty)
                      _infoLine('Notes', meet.notes!.trim()),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (canRecipientRespond) ...[
                ElevatedButton.icon(
                  onPressed: _submitting ? null : () => _respond('accept'),
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text(
                    'Confirm Meetup',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _submitting
                            ? null
                            : () => _showRequestNewTimeDialog(
                                  context,
                                  onSubmit: (isoTime, note) => _respond(
                                    'reschedule',
                                    proposedTime: isoTime,
                                    rescheduleNote: note,
                                  ),
                                ),
                        icon: const Icon(Icons.schedule, size: 16),
                        label: const Text(
                          'Propose New Time',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.bold),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _espressoBrown,
                          side: const BorderSide(color: _espressoBrown),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _submitting
                            ? null
                            : () async {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Decline Meetup'),
                                    content: const Text(
                                      'Decline this proposed meetup slot? Your approved application will remain intact so the listing owner can propose another time.',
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
                                          backgroundColor: Colors.red.shade700,
                                          foregroundColor: Colors.white,
                                        ),
                                        child: const Text('Decline'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm == true) {
                                  await _respond('decline');
                                }
                              },
                        icon: const Icon(Icons.close, size: 16),
                        label: const Text(
                          'Decline',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.bold),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red.shade700,
                          side: BorderSide(color: Colors.red.shade400),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.brown.shade200),
                  ),
                  child: Text(
                    rawStatus == 'reschedule_requested'
                        ? 'Reschedule requested. Waiting for the listing owner to confirm.'
                        : 'Waiting for ${meet.adopterName?.trim().isNotEmpty == true ? meet.adopterName!.trim() : 'the adopter'} to confirm this meetup.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _espressoBrown,
                    ),
                  ),
                ),
                if (widget.isDonor) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      showScheduleMeetupSheet(
                        widget.parentContext,
                        existingMeetup: meet,
                        onSuccess: widget.onUpdated,
                      );
                    },
                    icon: const Icon(Icons.edit_calendar, size: 16),
                    label: const Text(
                      'Edit / Reschedule Meetup',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _espressoBrown,
                      side: const BorderSide(color: _espressoBrown),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}
