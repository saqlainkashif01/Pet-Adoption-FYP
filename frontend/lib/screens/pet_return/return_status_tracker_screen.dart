import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../custom_widgets/app_back_button.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../custom_widgets/pet_match_loader.dart';
import '../../helpers/locator.dart';
import '../../models/pet_return_model.dart';
import '../../services/pet_return_service.dart';

class ReturnStatusTrackerScreen extends StatefulWidget {
  final PetReturnRequest? initialRequest;
  final int? requestId;

  const ReturnStatusTrackerScreen({
    super.key,
    this.initialRequest,
    this.requestId,
  });

  @override
  State<ReturnStatusTrackerScreen> createState() =>
      _ReturnStatusTrackerScreenState();
}

class _ReturnStatusTrackerScreenState extends State<ReturnStatusTrackerScreen> {
  final PetReturnService _returnService = locator<PetReturnService>();
  final ImagePicker _picker = ImagePicker();

  PetReturnRequest? _request;
  bool _isLoading = true;
  bool _isActionLoading = false;

  // Palette
  static const Color espresso = Color(0xFF3D1B00);
  static const Color darkBrown = Color(0xFF5D1F00);
  static const Color amber = Color(0xFFFF9B04);
  static const Color warmAmber = Color(0xFFFF7700);
  static const Color creamBg = Color(0xFFFDFBF7);

  @override
  void initState() {
    super.initState();
    _request = widget.initialRequest;
    if (_request != null) {
      _isLoading = false;
    } else {
      _refreshRequest();
    }
  }

  Future<void> _refreshRequest() async {
    setState(() => _isLoading = true);
    final myRequests = await _returnService.fetchMyRequests();
    final targetId = widget.requestId ?? widget.initialRequest?.requestId;

    if (mounted) {
      setState(() {
        if (targetId != null) {
          try {
            _request = myRequests.firstWhere((r) => r.requestId == targetId);
          } catch (_) {
            _request = myRequests.isNotEmpty ? myRequests.first : null;
          }
        } else if (myRequests.isNotEmpty) {
          _request = myRequests.first;
        }
        _isLoading = false;
      });
    }
  }

  Future<void> _onConfirmHandover() async {
    if (_request == null) return;

    // Optional confirmation photo
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: creamBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Confirm Physical Handover',
          style: TextStyle(color: espresso, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Are you sure you want to confirm the physical handover of the pet? You can optionally attach a proof photograph.',
          style: TextStyle(color: Colors.black87),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.black54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: espresso,
              foregroundColor: Colors.white,
            ),
            child: const Text('Proceed'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    // Offer taking a proof photo
    String? uploadedPhotoUrl;
    final takePhoto = await showModalBottomSheet<ImageSource?>(
      context: context,
      backgroundColor: creamBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Handover Proof Photograph (Optional)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: espresso,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.camera_alt, color: darkBrown),
                title: const Text('Take Live Handover Photo'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: darkBrown),
                title: const Text('Select from Gallery'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.skip_next, color: Colors.black54),
                title: const Text('Skip Photo Attachment'),
                onTap: () => Navigator.pop(ctx, null),
              ),
            ],
          ),
        ),
      ),
    );

    setState(() => _isActionLoading = true);

    if (takePhoto != null) {
      try {
        final xfile = await _picker.pickImage(source: takePhoto, imageQuality: 85);
        if (xfile != null) {
          uploadedPhotoUrl = await _returnService.uploadPhoto(xfile.path);
        }
      } catch (e) {
        debugPrint('Error picking handover photo: $e');
      }
    }

    final res = await _returnService.confirmHandover(
      _request!.requestId,
      photoUrl: uploadedPhotoUrl,
    );

    if (!mounted) return;
    setState(() => _isActionLoading = false);

    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Physical handover confirmed successfully!'),
          backgroundColor: const Color(0xFF2E7D32),
        ),
      );
      _refreshRequest();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Failed to confirm handover'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _openResubmitListingSheet() {
    if (_request == null) return;
    final existingData = _request!.rehomingListing?.listingData ?? {};

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ResubmitListingSheet(
        request: _request!,
        initialData: existingData,
        onSubmitted: () {
          Navigator.pop(ctx);
          _refreshRequest();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: creamBg,
      appBar: AppBar(
        backgroundColor: espresso,
        elevation: 0,
        leading: const AppBackButton(color: Colors.white),
        title: const Text(
          'Return & Rehoming Tracker',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Refresh Status',
            onPressed: _refreshRequest,
          ),
        ],
      ),
      body: _isLoading || _isActionLoading
          ? const PetMatchLoader(message: 'Updating status...')
          : _request == null
              ? _buildEmptyState()
              : RefreshIndicator(
                  color: darkBrown,
                  onRefresh: _refreshRequest,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildStatusHeaderCard(),
                        const SizedBox(height: 16),
                        if (_request!.isMoreInfoRequired) ...[
                          _buildAdminFeedbackCard(),
                          const SizedBox(height: 16),
                        ],
                        if (_request!.isHandoverPending) ...[
                          _buildHandoverCard(),
                          const SizedBox(height: 16),
                        ],
                        _buildPetSummaryCard(),
                        const SizedBox(height: 16),
                        _buildRequestDetailsCard(),
                        const SizedBox(height: 16),
                        _buildTimelineCard(),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.assignment_late_outlined, size: 64, color: Colors.black38),
          const SizedBox(height: 14),
          const Text(
            'No Return / Rehoming Request Found',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: espresso,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(backgroundColor: espresso),
            child: const Text('Go Back', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusHeaderCard() {
    final req = _request!;
    final statusColor = req.statusColor;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: statusColor.withOpacity(0.4)),
        boxShadow: [
          BoxShadow(
            color: statusColor.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                req.isReturnToDonor
                    ? 'Return to Original Donor'
                    : 'Public Rehoming Listing',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.black54,
                ),
              ),
              Text(
                'Request #${req.requestId}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.black45,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor.withOpacity(0.6)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      req.status,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _getStatusDescription(req.status, req.isReturnToDonor),
            style: const TextStyle(fontSize: 13, color: Colors.black87, height: 1.35),
          ),
        ],
      ),
    );
  }

  String _getStatusDescription(String status, bool isReturnToDonor) {
    switch (status) {
      case 'Donor Confirmation Pending':
        return 'The return request has been submitted and is awaiting confirmation from the original donor.';
      case 'Rehoming Approval Pending':
        return 'Your public rehoming request is under administrative review by PetMatch team.';
      case 'Listing Information Required':
        return 'Action Required: The administrator reviewed your submission and requested additional listing details or photos.';
      case 'Approved for Publication':
        return 'Listing approved! Physical custody verification and publication in progress.';
      case 'Handover Pending':
        return 'Return approved! Please confirm the physical handover once the pet is safely returned/handed over.';
      case 'Completed':
        return isReturnToDonor
            ? 'Pet successfully returned to the original donor. Ownership restored.'
            : 'Rehoming successfully completed.';
      case 'Published':
        return 'New verified pet rehoming listing is now live for community adoptions.';
      case 'Donor Declined':
        return 'The original donor declined the return request. Administrators will assist with public rehoming options.';
      default:
        return 'Current status: $status';
    }
  }

  Widget _buildAdminFeedbackCard() {
    final req = _request!;
    final notes = req.adminNotes ?? 'Please review and update the listing information.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: warmAmber.withOpacity(0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.feedback_outlined, color: warmAmber, size: 22),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Admin Feedback: Additional Info Required',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: darkBrown,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.amber.shade200),
            ),
            child: Text(
              notes,
              style: const TextStyle(fontSize: 13, color: Colors.black87, height: 1.4),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _openResubmitListingSheet,
              icon: const Icon(Icons.edit_note_rounded, size: 20),
              label: const Text(
                'Edit & Resubmit Listing Information',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: darkBrown,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHandoverCard() {
    final req = _request!;
    final adopterConfirmed = req.handoverConfirmedByAdopter;
    final receiverConfirmed = req.handoverConfirmedByReceiver;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF8E24AA).withOpacity(0.4)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8E24AA).withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.handshake_outlined, color: Color(0xFF8E24AA), size: 22),
              SizedBox(width: 8),
              Text(
                'Physical Handover Status',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: espresso,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildHandoverCheckRow('Adopter Handover Confirmation', adopterConfirmed),
          const SizedBox(height: 8),
          _buildHandoverCheckRow(
            req.isReturnToDonor
                ? 'Original Donor Confirmation'
                : 'Receiver / Admin Custody Confirmation',
            receiverConfirmed,
          ),
          const SizedBox(height: 14),
          if (!adopterConfirmed) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _onConfirmHandover,
                icon: const Icon(Icons.check_circle_outline, size: 20),
                label: const Text(
                  'Confirm Physical Handover',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF8E24AA),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'You confirmed physical handover. Awaiting recipient / admin confirmation to finalize.',
                      style: TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.w600),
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

  Widget _buildHandoverCheckRow(String title, bool confirmed) {
    return Row(
      children: [
        Icon(
          confirmed ? Icons.check_circle : Icons.radio_button_unchecked,
          color: confirmed ? const Color(0xFF2E7D32) : Colors.grey,
          size: 20,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: confirmed ? FontWeight.bold : FontWeight.normal,
              color: confirmed ? darkBrown : Colors.black54,
            ),
          ),
        ),
        Text(
          confirmed ? 'Confirmed' : 'Pending',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: confirmed ? const Color(0xFF2E7D32) : Colors.black45,
          ),
        ),
      ],
    );
  }

  Widget _buildPetSummaryCard() {
    final req = _request!;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 70,
              height: 70,
              child: req.petImage.isNotEmpty
                  ? AppNetworkImage(imageUrl: req.petImage, fit: BoxFit.cover)
                  : Container(
                      color: const Color(0xFFF0EAE1),
                      child: const Icon(Icons.pets, color: darkBrown, size: 32),
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  req.petName,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: espresso,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${req.breed} • ${req.species}',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 3),
                Text(
                  'Age: ${req.age.isNotEmpty ? req.age : "N/A"} • Gender: ${req.gender}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestDetailsCard() {
    final req = _request!;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Request Details',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: espresso,
            ),
          ),
          const SizedBox(height: 10),
          _buildDetailRow('Reason', req.reason),
          _buildDetailRow('Description', req.description),
          if (req.additionalInfo != null && req.additionalInfo!.isNotEmpty)
            _buildDetailRow('Additional Info', req.additionalInfo!),
          if (req.donorResponseNote != null && req.donorResponseNote!.isNotEmpty)
            _buildDetailRow('Donor Note', req.donorResponseNote!),
          if (req.photos.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'Attached Photographs:',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: espresso,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: req.photos.map((p) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 70,
                    height: 70,
                    child: AppNetworkImage(imageUrl: p.photoUrl, fit: BoxFit.cover),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 13, color: espresso),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineCard() {
    final req = _request!;
    final timeline = req.statusTimeline;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.timeline, color: darkBrown, size: 20),
              SizedBox(width: 8),
              Text(
                'Status Timeline',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: espresso,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (timeline.isEmpty)
            const Text(
              'No timeline updates yet.',
              style: TextStyle(fontSize: 13, color: Colors.black54),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: timeline.length,
              itemBuilder: (ctx, index) {
                final entry = timeline[index];
                final isLast = index == timeline.length - 1;

                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Line & Dot
                      Column(
                        children: [
                          Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: isLast ? warmAmber : darkBrown,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isLast ? amber : espresso,
                                width: 2,
                              ),
                            ),
                          ),
                          if (!isLast)
                            Expanded(
                              child: Container(
                                width: 2,
                                color: Colors.grey.shade300,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      // Content
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    entry.status,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: isLast ? warmAmber : espresso,
                                    ),
                                  ),
                                  if (entry.timestamp.isNotEmpty)
                                    Text(
                                      entry.timestamp.length >= 10
                                          ? entry.timestamp.substring(0, 10)
                                          : entry.timestamp,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.black45,
                                      ),
                                    ),
                                ],
                              ),
                              if (entry.actorRole.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'By: ${entry.actorRole.toUpperCase()}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                              if (entry.note.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  entry.note,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _ResubmitListingSheet extends StatefulWidget {
  final PetReturnRequest request;
  final Map<String, dynamic> initialData;
  final VoidCallback onSubmitted;

  const _ResubmitListingSheet({
    required this.request,
    required this.initialData,
    required this.onSubmitted,
  });

  @override
  State<_ResubmitListingSheet> createState() => _ResubmitListingSheetState();
}

class _ResubmitListingSheetState extends State<_ResubmitListingSheet> {
  final PetReturnService _returnService = locator<PetReturnService>();
  final ImagePicker _picker = ImagePicker();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _typeCtrl;
  late final TextEditingController _breedCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _genderCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _healthCtrl;
  late final TextEditingController _vaccineCtrl;
  late final TextEditingController _behaviorCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _reqsCtrl;

  final List<String> _newPhotos = [];
  bool _isUploadingPhoto = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final d = widget.initialData;
    _nameCtrl = TextEditingController(text: d['pet_name'] ?? widget.request.petName);
    _typeCtrl = TextEditingController(text: d['animal_type'] ?? widget.request.species);
    _breedCtrl = TextEditingController(text: d['breed'] ?? widget.request.breed);
    _ageCtrl = TextEditingController(text: d['age'] ?? widget.request.age);
    _genderCtrl = TextEditingController(text: d['gender'] ?? widget.request.gender);
    _descCtrl = TextEditingController(text: d['description'] ?? widget.request.description);
    _healthCtrl = TextEditingController(text: d['health_info'] ?? '');
    _vaccineCtrl = TextEditingController(text: d['vaccination_info'] ?? '');
    _behaviorCtrl = TextEditingController(text: d['behavior_temperament'] ?? '');
    _locationCtrl = TextEditingController(text: d['current_location'] ?? '');
    _reqsCtrl = TextEditingController(text: d['adoption_requirements'] ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _typeCtrl.dispose();
    _breedCtrl.dispose();
    _ageCtrl.dispose();
    _genderCtrl.dispose();
    _descCtrl.dispose();
    _healthCtrl.dispose();
    _vaccineCtrl.dispose();
    _behaviorCtrl.dispose();
    _locationCtrl.dispose();
    _reqsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, imageQuality: 85);
      if (file == null) return;
      setState(() => _isUploadingPhoto = true);
      final url = await _returnService.uploadPhoto(file.path);
      if (mounted) {
        setState(() {
          _isUploadingPhoto = false;
          if (url != null) _newPhotos.add(url);
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  Future<void> _submit() async {
    setState(() => _isSubmitting = true);

    final listingData = {
      'pet_name': _nameCtrl.text.trim(),
      'animal_type': _typeCtrl.text.trim(),
      'breed': _breedCtrl.text.trim(),
      'age': _ageCtrl.text.trim(),
      'gender': _genderCtrl.text.trim(),
      'description': _descCtrl.text.trim(),
      'health_info': _healthCtrl.text.trim(),
      'vaccination_info': _vaccineCtrl.text.trim(),
      'behavior_temperament': _behaviorCtrl.text.trim(),
      'current_location': _locationCtrl.text.trim(),
      'adoption_requirements': _reqsCtrl.text.trim(),
    };

    final photosPayload = _newPhotos.map((url) => {
          'photo_url': url,
          'photo_type': 'rehoming_listing',
        }).toList();

    final res = await _returnService.updateListingInfo(
      widget.request.requestId,
      listingData,
      photos: photosPayload.isNotEmpty ? photosPayload : null,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (res['success'] == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Listing information updated successfully!'),
          backgroundColor: Color(0xFF2E7D32),
        ),
      );
      widget.onSubmitted();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'Failed to update listing'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const espresso = Color(0xFF3D1B00);
    const darkBrown = Color(0xFF5D1F00);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (_, scrollCtrl) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFFDFBF7),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: ListView(
            controller: scrollCtrl,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Update Rehoming Listing Information',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: espresso,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Please update the requested listing information and attach any supporting photos for admin review.',
                style: TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 16),
              _field('Pet Name', _nameCtrl),
              _field('Animal Type', _typeCtrl),
              _field('Breed', _breedCtrl),
              _field('Age', _ageCtrl),
              _field('Gender', _genderCtrl),
              _field('Description', _descCtrl, maxLines: 3),
              _field('Health Info', _healthCtrl),
              _field('Vaccination Info', _vaccineCtrl),
              _field('Behavior & Temperament', _behaviorCtrl),
              _field('Current Location', _locationCtrl),
              _field('Adoption Requirements', _reqsCtrl, maxLines: 2),
              const SizedBox(height: 12),
              const Text(
                'Attach Additional Photos (Optional):',
                style: TextStyle(fontWeight: FontWeight.bold, color: espresso),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _isUploadingPhoto ? null : () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt, size: 16),
                    label: const Text('Camera'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _isUploadingPhoto ? null : () => _pickPhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library, size: 16),
                    label: const Text('Gallery'),
                  ),
                ],
              ),
              if (_newPhotos.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: _newPhotos
                      .map((u) => ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SizedBox(
                              width: 60,
                              height: 60,
                              child: AppNetworkImage(imageUrl: u, fit: BoxFit.cover),
                            ),
                          ))
                      .toList(),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: darkBrown,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isSubmitting
                      ? const CupertinoActivityIndicator(color: Colors.white)
                      : const Text(
                          'Submit Updated Listing',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _field(String label, TextEditingController ctrl, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF3D1B00)),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: ctrl,
            maxLines: maxLines,
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ],
      ),
    );
  }
}
