import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/stateful_wrapper.dart';
import 'package:petadoption/helpers/date_formatter.dart';
import 'package:petadoption/models/response_models/secure_meetup.dart';
import 'package:petadoption/viewModel/admin_view_models/secureMeetup_admin_view_model.dart';
import 'package:petadoption/views/widgets/meetups_bottom_sheets.dart';
import 'package:provider/provider.dart';
import '../../helpers/locator.dart';
import '../../services/api_service.dart';
import '../../services/dialog_service.dart';
import '../../services/global_service.dart';

class MeetupModal extends StatelessWidget {
  final String userId;
  final String adopterId;
  MeetupModal({
    super.key,
    required this.userId,
    required this.adopterId,
  });

  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<SecureMeetupAdminViewModel>();
    final meet = viewModel.meets;
    final currentUserId =
        locator<GlobalService>().getuser()?.userId.toString().trim() ?? '';
    final isDonor = meet != null
        ? (currentUserId.isNotEmpty &&
            meet.donorId?.toString().trim() == currentUserId &&
            meet.adopterId?.toString().trim() != currentUserId)
        : viewModel.isDonor;

    return StatefulWrapper(
      onInit: () async {
        await viewModel.intialMeetupSetup(userId, adopterId);
      },
      onDispose: () {},
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: const Color(0xFFFAF6F0),
        appBar: AppBar(
          backgroundColor: const Color(0xFF3D1B00),
          foregroundColor: Colors.white,
          title: Text(
            viewModel.isUpdate ? 'Meetup Details' : 'Schedule Meetup',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: viewModel.initailizing
            ? const Center(
                child: CupertinoActivityIndicator(
                  radius: 16,
                  color: Color(0xFF3D1B00),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFFE67E00).withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        meet?.petName ??
                            (viewModel.petNameController.text.isNotEmpty
                                ? viewModel.petNameController.text
                                : 'Pet Handover'),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF3D1B00),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (meet != null) ...[
                        _detailRow('Location', meet.location ?? 'Not specified'),
                        _detailRow(
                            'Date & Time', formatMeetupDateTime(meet.time)),
                        if (meet.notes != null && meet.notes!.trim().isNotEmpty)
                          _detailRow('Notes', meet.notes!.trim()),
                        _detailRow(
                            'Status', (meet.status ?? 'proposed').toUpperCase()),
                        const SizedBox(height: 16),
                        if (!meet.isCompleted &&
                            ((meet.status ?? '').toLowerCase() == 'scheduled' ||
                                (meet.status ?? '').toLowerCase() ==
                                    'confirmed' ||
                                (meet.isAcceptedByDonor == true &&
                                    meet.isAcceptedByAdopter == true))) ...[
                          ElevatedButton.icon(
                            onPressed: () async {
                              SecureMeetup secure = SecureMeetup(
                                meetupId: meet.meetupId,
                                approval: 'Pending',
                                location: meet.location,
                                latitude: meet.latitude,
                                longitude: meet.longitude,
                                time: meet.time,
                              );
                              if (meet.meetupId != null &&
                                  meet.meetupId!.trim().isNotEmpty) {
                                try {
                                  final res = await locator<IAPIService>()
                                      .getSecureMeetupsByMeetupID(
                                          SecureMeetup(meetupId: meet.meetupId));
                                  if (res.errorCode == 'PA0004' &&
                                      res.data is Map<String, dynamic>) {
                                    secure = SecureMeetup.fromJson(
                                        res.data as Map<String, dynamic>);
                                  }
                                } catch (_) {}
                              }
                              secure.meetupinfo = meet;
                              secure.location ??= meet.location;
                              secure.latitude ??= meet.latitude;
                              secure.longitude ??= meet.longitude;
                              secure.time ??= meet.time;
                              if (!context.mounted) return;
                              Navigator.pop(context);
                              await viewModel.gotoEditSecure(secure);
                            },
                            icon: const Icon(Icons.verified_user_outlined),
                            label: const Text(
                              'Proceed to Secure Meetup / Handover',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF3D1B00),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (isDonor && !meet.isCompleted)
                          ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              showScheduleMeetupSheet(
                                context,
                                existingMeetup: meet,
                              );
                            },
                            icon: const Icon(Icons.edit_calendar),
                            label: const Text(
                              'Edit Meetup Schedule',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFE67E00),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                      ] else ...[
                        const Text(
                          'Meetups can only be scheduled by the pet owner or NGO after approving the adopter\'s application.',
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFF3D1B00),
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (isDonor)
                          ElevatedButton.icon(
                            onPressed: () async {
                              final res = await locator<IAPIService>()
                                  .getAdoptionApplications();
                              if (!context.mounted) return;
                              if (res.errorCode == 'PA0004' &&
                                  res.data is List) {
                                final apps = (res.data as List)
                                    .whereType<Map>()
                                    .map((e) => Map<String, dynamic>.from(e))
                                    .where((a) =>
                                        (a['status'] ?? '')
                                                .toString()
                                                .toLowerCase() ==
                                            'approved' &&
                                        (a['donor_id'] ?? '')
                                                .toString()
                                                .trim() ==
                                            currentUserId &&
                                        (a['adopter_id'] ?? '')
                                                .toString()
                                                .trim() !=
                                            currentUserId)
                                    .toList();
                                if (apps.isEmpty) {
                                  locator<IDialogService>().showBeautifulToast(
                                      'Approve an adoption application first before scheduling a meetup.');
                                  return;
                                }
                                Navigator.pop(context);
                                showScheduleMeetupSheet(
                                  context,
                                  approvedApplications: apps,
                                );
                              }
                            },
                            icon: const Icon(Icons.event_available),
                            label: const Text(
                              'Schedule Meetup from Approved Application',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF3D1B00),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.brown.shade700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Color(0xFF3D1B00)),
            ),
          ),
        ],
      ),
    );
  }
}
