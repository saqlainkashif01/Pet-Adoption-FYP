import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../custom_widgets/admin_ui.dart';
import '../../helpers/locator.dart';
import '../../models/response_models/meetup.dart';
import '../../services/api_service.dart';
import '../../services/dialog_service.dart';
import '../../services/global_service.dart';
import '../../services/navigation_service.dart';
import '../../services/pet_discovery_service.dart';
import '../../widgets/compatibility_breakdown_card.dart';
import '../widgets/meetups_bottom_sheets.dart';

class AdoptionApplicationModal extends StatefulWidget {
  final String petId;
  final String petName;
  final String? petImage;
  final double? compatibilityScore;

  const AdoptionApplicationModal({
    super.key,
    required this.petId,
    required this.petName,
    this.petImage,
    this.compatibilityScore,
  });

  @override
  State<AdoptionApplicationModal> createState() =>
      _AdoptionApplicationModalState();
}

class _AdoptionApplicationModalState extends State<AdoptionApplicationModal> {
  final _formKey = GlobalKey<FormState>();
  final _professionController = TextEditingController();
  final _reasonController = TextEditingController();

  String _livingEnvironment = 'House with Yard';
  String _experience = 'First-Time Pet Owner';
  String _aloneTime = 'Someone Home Most Day';
  String _household = 'No Other Pets or Kids';

  bool _submitting = false;
  double? _compatibilityScore;
  Map<String, dynamic>? _compatibilityBreakdown;

  final List<String> _professionChips = [
    'Student',
    'Salaried',
    'Business / Self-Employed',
    'Work from Home',
    'NGO / Shelter Staff',
  ];

  final List<String> _environments = [
    'House with Yard',
    'House without Yard',
    'Apartment / Flat',
    'Farmhouse / Open Compound',
    'Verified Shelter Facility',
  ];

  final List<String> _experienceOptions = [
    'First-Time Pet Owner',
    'Previously Owned Pets',
    'Currently Have Pets',
    'Experienced / Rescue Care',
  ];

  final List<String> _aloneTimeOptions = [
    'Someone Home Most Day',
    'Under 4 Hours',
    '4–6 Hours',
    '6–8 Hours',
  ];

  final List<String> _householdOptions = [
    'No Other Pets or Kids',
    'Other Pets at Home',
    'Young Children at Home',
    'Both Pets & Children',
  ];

  final List<String> _reasonChips = [
    'Loving family companion',
    'Safe & active forever home',
    'Shelter intake & rehabilitation',
  ];

  @override
  void initState() {
    super.initState();
    _compatibilityScore = widget.compatibilityScore;
    _checkRoleDefaults();
    if (_compatibilityScore == null) {
      _loadCompatibilityScore();
    }
  }

  Future<void> _loadCompatibilityScore() async {
    try {
      final res = await PetDiscoveryService.petMatch(widget.petId);
      if (res['questionnaire_required'] == true) return;
      final match = res['match'];
      if (match is Map<String, dynamic>) {
        _compatibilityBreakdown = Map<String, dynamic>.from(match);
        final rawScore = match['match_score'] ?? match['score'];
        if (rawScore is num) {
          _compatibilityScore = rawScore.toDouble();
        }
      }
    } catch (_) {}
  }

  void _checkRoleDefaults() {
    final globalService = locator<GlobalService>();
    final role = globalService.activeRole.toLowerCase();
    final isNgo = role == 'ngo' || globalService.isNgoUser;
    if (isNgo) {
      _professionController.text = 'NGO / Shelter Staff';
      _livingEnvironment = 'Verified Shelter Facility';
      _experience = 'Experienced / Rescue Care';
      _household = 'Other Pets at Home';
    }
  }

  @override
  void dispose() {
    _professionController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    try {
      final api = locator<IAPIService>();
      final dialog = locator<IDialogService>();
      final nav = locator<NavigationService>();

      final formattedExperience =
          '$_experience | Alone: $_aloneTime | Household: $_household';

      if (_compatibilityScore == null) {
        await _loadCompatibilityScore();
      }

      final res = await api.applyForAdoption(
        petId: widget.petId,
        profession: _professionController.text.trim(),
        reason: _reasonController.text.trim(),
        experience: formattedExperience,
        livingEnvironment: _livingEnvironment,
        compatibilityScore: _compatibilityScore,
        compatibilityBreakdown: _compatibilityBreakdown,
      );

      if (res.errorCode == 'PA0004' && res.data is Map) {
        final data = res.data as Map<String, dynamic>;
        final status = data['status']?.toString() ?? '';
        final isKycVerified = data['is_kyc_verified'] == true;

        if (!mounted) return;
        Navigator.of(context).pop(true);

        final isNgoUser = locator<GlobalService>().isNgoUser ||
            locator<GlobalService>().activeRole.toLowerCase() == 'ngo';

        if (!isNgoUser &&
            (!isKycVerified || status == 'Pending Identity Verification')) {
          // Adopter's CNIC is not yet verified -> prompt/route to complete CNIC upload
          _showKycPromptDialog(nav);
        } else {
          dialog.showBeautifulToast(
              'Application submitted! It is now pending owner approval.');
        }
      } else {
        if (!mounted) return;
        final msg = res.data is Map
            ? (res.data['message'] ?? 'Could not submit application.')
            : (res.data?.toString() ?? 'Could not submit application.');
        dialog.showBeautifulToast(msg.toString());
      }
    } catch (e) {
      if (mounted) {
        locator<IDialogService>().showBeautifulToast(
            'Error submitting application. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showKycPromptDialog(NavigationService nav) {
    final context = nav.navigatorKey.currentContext;
    if (context == null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFFF9F0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: Color(0xFFFF7700), size: 28),
            SizedBox(width: 10),
            Flexible(
              child: Text(
                'Identity Verification Required',
                style: TextStyle(
                  color: Color(0xFF5D1F00),
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your application for ${widget.petName} has been submitted!',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            const SizedBox(height: 8),
            const Text(
              'Status: Pending Identity Verification\n\n'
              'To advance to pet owner review, university regulations and PetMatch AI require verified CNIC documents (Front, Back, and 13-digit number).',
              style: TextStyle(fontSize: 13, color: Color(0xFF5D4037)),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Later', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5D1F00),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              nav.pushNamed(Routes.userverification,
                  data: null, args: TransitionType.fade);
            },
            child: const Text('Upload CNIC Now'),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String labelText,
    String? hintText,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      labelStyle: const TextStyle(
        color: Color(0xFF5D1F00),
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFFFE0B2)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFFFE0B2)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF5D1F00), width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFFFF9F0),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Adoption Application',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF5D1F00),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Applying for ${widget.petName}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFFFF7700),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Color(0xFF5D1F00)),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(color: Color(0xFFFFE0B2), height: 24),

              // 1. Profession / Occupation *
              TextFormField(
                controller: _professionController,
                decoration: _fieldDecoration(
                  labelText: 'Profession / Occupation *',
                  hintText: 'e.g. Software Engineer, Teacher, Student',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter your profession';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),

              // Quick-fill chips for Profession
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _professionChips.map((chipText) {
                    final isSelected =
                        _professionController.text.trim() == chipText;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        label: Text(
                          chipText,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF5D1F00),
                          ),
                        ),
                        backgroundColor: isSelected
                            ? const Color(0xFF5D1F00)
                            : Colors.white,
                        side: BorderSide(
                          color: isSelected
                              ? const Color(0xFF5D1F00)
                              : const Color(0xFFFFD180),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 0),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          setState(() {
                            _professionController.text = chipText;
                          });
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 14),

              // 2. Living Environment * (Dropdown)
              DropdownButtonFormField<String>(
                value: _livingEnvironment,
                isExpanded: true,
                decoration: _fieldDecoration(
                  labelText: 'Living Environment *',
                ),
                dropdownColor: const Color(0xFFFFF9F0),
                items: _environments.map((env) {
                  return DropdownMenuItem(
                    value: env,
                    child: Text(
                      env,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF2E1500),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _livingEnvironment = val);
                },
              ),
              const SizedBox(height: 14),

              // 3. Previous Pet Experience * (Dropdown)
              DropdownButtonFormField<String>(
                value: _experience,
                isExpanded: true,
                decoration: _fieldDecoration(
                  labelText: 'Previous Pet Experience *',
                ),
                dropdownColor: const Color(0xFFFFF9F0),
                items: _experienceOptions.map((exp) {
                  return DropdownMenuItem(
                    value: exp,
                    child: Text(
                      exp,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF2E1500),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _experience = val);
                },
              ),
              const SizedBox(height: 14),

              // 4. Daily Time Pet Will Be Alone * (Dropdown)
              DropdownButtonFormField<String>(
                value: _aloneTime,
                isExpanded: true,
                decoration: _fieldDecoration(
                  labelText: 'Daily Time Pet Will Be Alone *',
                ),
                dropdownColor: const Color(0xFFFFF9F0),
                items: _aloneTimeOptions.map((time) {
                  return DropdownMenuItem(
                    value: time,
                    child: Text(
                      time,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF2E1500),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _aloneTime = val);
                },
              ),
              const SizedBox(height: 14),

              // 5. Household Setup * (Dropdown)
              DropdownButtonFormField<String>(
                value: _household,
                isExpanded: true,
                decoration: _fieldDecoration(
                  labelText: 'Household Setup *',
                ),
                dropdownColor: const Color(0xFFFFF9F0),
                items: _householdOptions.map((h) {
                  return DropdownMenuItem(
                    value: h,
                    child: Text(
                      h,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF2E1500),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _household = val);
                },
              ),
              const SizedBox(height: 14),

              // 6. Reason for Adopting * (Compact 2-line Text Field + Quick Chips)
              TextFormField(
                controller: _reasonController,
                maxLines: 2,
                decoration: _fieldDecoration(
                  labelText: 'Reason for Adopting *',
                  hintText: 'Why do you want to adopt this pet?',
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please explain your reason for adopting';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),

              // Quick starter chips for Reason
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _reasonChips.map((chipText) {
                    final isSelected =
                        _reasonController.text.trim() == chipText;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        label: Text(
                          chipText,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF5D1F00),
                          ),
                        ),
                        backgroundColor: isSelected
                            ? const Color(0xFF5D1F00)
                            : Colors.white,
                        side: BorderSide(
                          color: isSelected
                              ? const Color(0xFF5D1F00)
                              : const Color(0xFFFFD180),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 0),
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          setState(() {
                            _reasonController.text = chipText;
                          });
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 22),

              if (locator<GlobalService>().getuser()?.isLessTrusted == true) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFB91C1C).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.gpp_bad_rounded,
                              color: Color(0xFFB91C1C), size: 18),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Adoption Requests Locked',
                              style: TextStyle(
                                color: Color(0xFFB91C1C),
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'New adoptions are locked because your account is marked Less Trusted due to a post-adoption check-in overdue by 7+ days.',
                        style: TextStyle(
                          color: Color(0xFF7F1D1D),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            locator<NavigationService>().pushNamed(
                              Routes.postAdoptionCheckups,
                              data: null,
                              args: TransitionType.fade,
                            );
                          },
                          icon:
                              const Icon(Icons.fact_check_outlined, size: 16),
                          label: const Text('Go to Welfare Checkups'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF5D1F00),
                            side: const BorderSide(color: Color(0xFF5D1F00)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Submit Button
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5D1F00),
                  disabledBackgroundColor: Colors.grey.shade400,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: (_submitting ||
                        locator<GlobalService>().getuser()?.isLessTrusted ==
                            true)
                    ? null
                    : _submit,
                child: _submitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CupertinoActivityIndicator(
                          color: Colors.white,
                          radius: 10,
                        ),
                      )
                    : const Text(
                        'Submit Adoption Application',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdoptionReviewModal extends StatefulWidget {
  final Map<String, dynamic> application;
  final String? petOwnerId;
  final VoidCallback? onReviewed;

  const AdoptionReviewModal({
    super.key,
    required this.application,
    this.petOwnerId,
    this.onReviewed,
  });

  @override
  State<AdoptionReviewModal> createState() => _AdoptionReviewModalState();
}

class _AdoptionReviewModalState extends State<AdoptionReviewModal> {
  bool _busy = false;
  Meetup? _existingMeetup;
  Map<String, dynamic>? _breakdownData;
  bool _loadingBreakdown = false;

  @override
  void initState() {
    super.initState();
    _initCompatibilityBreakdown();
    _loadExistingMeetup();
  }

  void _initCompatibilityBreakdown() {
    final raw = widget.application['compatibility_breakdown'];
    if (raw is Map<String, dynamic>) {
      _breakdownData = Map<String, dynamic>.from(raw);
      return;
    }
    if (raw is Map) {
      _breakdownData = Map<String, dynamic>.from(raw);
      return;
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          _breakdownData = Map<String, dynamic>.from(decoded);
          return;
        }
      } catch (_) {}
    }

    final petId = (widget.application['pet_id'] ?? '').toString().trim();
    final adopterId = (widget.application['adopter_id'] ?? '').toString().trim();
    if (petId.isNotEmpty && adopterId.isNotEmpty) {
      _fetchApplicantBreakdown(petId, adopterId);
    }
  }

  Future<void> _fetchApplicantBreakdown(String petId, String adopterId) async {
    setState(() => _loadingBreakdown = true);
    try {
      final res = await PetDiscoveryService.petMatchForAdopter(
        petId,
        adopterId: adopterId,
      );
      if (!mounted) return;
      final match = res['match'];
      if (res['questionnaire_required'] != true && match is Map) {
        setState(() {
          _breakdownData = Map<String, dynamic>.from(match);
        });
      }
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _loadingBreakdown = false);
      }
    }
  }

  Future<void> _loadExistingMeetup() async {
    final app = widget.application;
    final status = (app['status'] ?? '').toString().toLowerCase().trim();
    final currentUserId =
        locator<GlobalService>().getuser()?.userId.toString().trim() ?? '';
    final donorId = (app['donor_id'] ?? '').toString().trim();
    final petId = (app['pet_id'] ?? '').toString().trim();
    final adopterId = (app['adopter_id'] ?? '').toString().trim();
    final resolvedPetOwnerId = (widget.petOwnerId ??
            app['pet_owner_id'] ??
            app['pet_user_id'] ??
            app['owner_id'] ??
            donorId)
        .toString()
        .trim();
    final isSentByMe = currentUserId.isNotEmpty && adopterId == currentUserId;
    final isReceivedForMyPet = !isSentByMe &&
        currentUserId.isNotEmpty &&
        (donorId == currentUserId || resolvedPetOwnerId == currentUserId);
    if (status != 'approved' ||
        (!isSentByMe && !isReceivedForMyPet) ||
        petId.isEmpty ||
        adopterId.isEmpty) {
      return;
    }

    try {
      final res =
          await locator<IAPIService>().getMeetupsByPetId(Meetup(petId: petId));
      if (!mounted) return;
      if (res.errorCode == 'PA0004' && res.data is List) {
        for (final raw in (res.data as List)) {
          if (raw is! Map) continue;
          final m = Meetup.fromJson(Map<String, dynamic>.from(raw));
          final mStatus = (m.status ?? 'proposed').toLowerCase().trim();
          if (m.petId?.toString().trim() == petId &&
              m.donorId?.toString().trim() == donorId &&
              m.adopterId?.toString().trim() == adopterId &&
              mStatus != 'declined' &&
              mStatus != 'cancelled') {
            setState(() => _existingMeetup = m);
            return;
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _review(String status) async {
    final dialog = locator<IDialogService>();
    final api = locator<IAPIService>();

    String? reason;
    if (status == 'Rejected') {
      final controller = TextEditingController();
      final route = DialogRoute<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Reject Application'),
          content: TextField(
            controller: controller,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Rejection Reason *',
              hintText: 'Explain why the application is declined',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () {
                if (controller.text.trim().isEmpty) {
                  dialog.showBeautifulToast('Please provide a reason');
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Confirm Reject'),
            ),
          ],
        ),
      );
      final confirmed = await Navigator.of(context).push(route);
      reason = controller.text.trim();
      controller.dispose();
      if (confirmed != true) return;
    }

    setState(() => _busy = true);
    try {
      final appId = widget.application['application_id']?.toString() ?? '';
      final res = await api.reviewAdoptionApplication(
        appId,
        status: status,
        reason: reason,
      );

      if (res.errorCode == 'PA0004') {
        if (!mounted) return;
        Navigator.of(context).pop();
        dialog.showBeautifulToast('Application ${status.toLowerCase()} successfully.');
        widget.onReviewed?.call();
      } else {
        if (!mounted) return;
        final msg = res.data is Map ? res.data['message'] : res.data?.toString();
        dialog.showBeautifulToast(msg?.toString() ?? 'Failed to review application');
      }
    } catch (e) {
      if (mounted) {
        dialog.showBeautifulToast('Error reviewing application: $e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _withdraw() async {
    final dialog = locator<IDialogService>();
    final api = locator<IAPIService>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFFF9F0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Withdraw Adoption Request?',
          style: TextStyle(
            color: Color(0xFF5D1F00),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: const Text(
          'Are you sure you want to withdraw your pending adoption request? You can apply again later if the pet is still available.',
          style: TextStyle(fontSize: 13, color: Color(0xFF5D4037)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Request',
                style: TextStyle(color: Color(0xFF8D6E63))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5D1F00),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Withdraw Request'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      final appId = widget.application['application_id']?.toString() ?? '';
      final res = await api.withdrawAdoptionApplication(appId);

      if (res.errorCode == 'PA0004') {
        if (!mounted) return;
        Navigator.of(context).pop();
        dialog.showBeautifulToast('Adoption request withdrawn.');
        widget.onReviewed?.call();
      } else {
        if (!mounted) return;
        final msg = res.data is Map ? res.data['message'] : res.data?.toString();
        dialog.showBeautifulToast(
            msg?.toString() ?? 'Failed to withdraw application');
      }
    } catch (e) {
      if (mounted) {
        dialog.showBeautifulToast('Error withdrawing application: $e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = widget.application;
    final petName = app['pet_name'] ?? 'Pet';
    final adopterName = app['adopter_name'] ?? 'Adopter';
    final profession = app['profession'] ?? 'Not specified';
    final reason = app['reason'] ?? 'Not specified';
    final experience = app['experience'] ?? 'None mentioned';
    final livingEnv = app['living_environment'] ?? 'Standard';
    final rawStatus = (app['status'] ?? 'pending').toString();
    final isAdopterNgo = (app['adopter_role'] ?? '').toString().toLowerCase() == 'ngo';
    final isKycVerified = app['is_kyc_verified'] == true || isAdopterNgo;

    // Normalize display status according to applicant verification state:
    // If applicant is verified (NGO or CNIC verified), never render "Pending Identity Verification".
    // Render "Pending Donor Approval" when status is pending, or "Approved" when approved.
    final sLower = rawStatus.toLowerCase().trim();
    final isPending = sLower == 'pending' ||
        sLower == 'pending_verification' ||
        sLower == 'pending_identity_verification' ||
        sLower == 'pending identity verification' ||
        sLower == 'pending owner approval' ||
        sLower == 'pending donor approval';
    final isApproved = sLower == 'approved';

    final currentUserId =
        (locator<GlobalService>().getuser()?.userId ?? '').toString().trim();
    final adopterId = (app['adopter_id'] ?? '').toString().trim();
    final donorId = (app['donor_id'] ?? '').toString().trim();
    final resolvedPetOwnerId = (widget.petOwnerId ??
            app['pet_owner_id'] ??
            app['pet_user_id'] ??
            app['owner_id'] ??
            donorId)
        .toString()
        .trim();

    final isSentByMe = currentUserId.isNotEmpty && adopterId == currentUserId;
    final isReceivedForMyPet = !isSentByMe &&
        currentUserId.isNotEmpty &&
        (donorId == currentUserId || resolvedPetOwnerId == currentUserId);

    final String statusDisplay;
    if (isApproved) {
      statusDisplay = 'Approved';
    } else if (isPending) {
      statusDisplay = isKycVerified ? 'Pending Donor Approval' : 'Pending Identity Verification';
    } else if (sLower == 'rejected') {
      statusDisplay = 'Rejected';
    } else if (sLower == 'withdrawn' || sLower == 'cancelled') {
      statusDisplay = 'Withdrawn';
    } else {
      statusDisplay = rawStatus;
    }

    final canApprove = isReceivedForMyPet && isKycVerified && isPending;

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFFFF9F0),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.all(22),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isSentByMe
                            ? 'Your Adoption Application'
                            : 'Adoption Application Review',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF5D1F00),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Application for $petName from $adopterName',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFFFF7700),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Color(0xFF5D1F00)),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const Divider(color: Color(0xFFFFE0B2), height: 24),

            // KYC & Track Record Badges
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isKycVerified ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isKycVerified ? const Color(0xFF81C784) : const Color(0xFFFFB74D),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isKycVerified ? Icons.verified : Icons.pending,
                        color: isKycVerified ? const Color(0xFF2E7D32) : const Color(0xFFEF6C00),
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isAdopterNgo
                            ? 'Verified NGO / Shelter'
                            : (isKycVerified ? 'Identity Verified' : 'KYC Pending'),
                        style: TextStyle(
                          color: isKycVerified ? const Color(0xFF2E7D32) : const Color(0xFFEF6C00),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (app['trust_tier'] != null ||
                    app['adopter_is_adoption_restricted'] == true ||
                    app['adopter_is_adoption_restricted'] == 1 ||
                    (app['adopter_trust_status'] ?? '')
                            .toString()
                            .toLowerCase() ==
                        'less_trusted')
                  AdopterTrackRecordBadge(
                    trustTier: app['trust_tier']?.toString() ??
                        ((app['adopter_is_adoption_restricted'] == true ||
                                app['adopter_is_adoption_restricted'] == 1 ||
                                (app['adopter_trust_status'] ?? '')
                                        .toString()
                                        .toLowerCase() ==
                                    'less_trusted')
                            ? 'less_trusted_7d'
                            : null),
                    completedAdoptionsCount: int.tryParse(
                            app['completed_adoptions_count']?.toString() ??
                                '0') ??
                        0,
                    maxOverdueDays: int.tryParse(
                            app['max_overdue_days']?.toString() ?? '0') ??
                        0,
                  ),
              ],
            ),
            Builder(
              builder: (context) {
                final summaryText = adopterTrackRecordSummaryText(
                  trustTier: app['trust_tier']?.toString(),
                  completedAdoptionsCount: int.tryParse(
                          app['completed_adoptions_count']?.toString() ??
                              '0') ??
                      0,
                  onTimeCheckinsCount: int.tryParse(
                          app['on_time_checkins_count']?.toString() ?? '0') ??
                      0,
                  maxOverdueDays: int.tryParse(
                          app['max_overdue_days']?.toString() ?? '0') ??
                      0,
                );
                if (summaryText == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.fact_check_outlined,
                          size: 14, color: AdminTheme.textMuted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          summaryText,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AdminTheme.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 12),

            if (_loadingBreakdown || _breakdownData != null)
              CompatibilityBreakdownCard(
                matchData: _breakdownData,
                isLoading: _loadingBreakdown,
                initiallyExpanded: true,
              ),

            const SizedBox(height: 8),

            // Info Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFFFE0B2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _infoField('Adopter', adopterName),
                  _infoField('Profession', profession),
                  _infoField('Living Environment', livingEnv),
                  _infoField('Pet Experience', experience),
                  _infoField('Reason for Adopting', reason),
                  _infoField('Application Status', statusDisplay, isStatus: true),
                ],
              ),
            ),
            const SizedBox(height: 20),

            if (!isKycVerified)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFFB74D)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline,
                        color: Color(0xFFEF6C00), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isSentByMe
                            ? 'Your identity (CNIC) must be Admin-verified before the owner can approve this application.'
                            : 'Adopter identity (CNIC) must be Admin-verified before you can approve this application.',
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF5D4037)),
                      ),
                    ),
                  ],
                ),
              ),

            // Per-Application Ownership Actions (Sent by Me vs Received for My Pet)
            if (isSentByMe) ...[
              Center(
                child: Text(
                  'Application Status: $statusDisplay',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isApproved
                        ? const Color(0xFF2E7D32)
                        : (sLower == 'rejected'
                            ? Colors.red
                            : const Color(0xFF5D1F00)),
                  ),
                ),
              ),
              if (isPending) ...[
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF5D1F00),
                    side: const BorderSide(color: Color(0xFF5D1F00)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _busy ? null : _withdraw,
                  icon: _busy
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CupertinoActivityIndicator(radius: 8),
                        )
                      : const Icon(Icons.undo_rounded, size: 18),
                  label: const Text(
                    'Withdraw Request',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ] else if (isApproved) ...[
                const SizedBox(height: 14),
                if (_existingMeetup == null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAF6F0),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFE67E00).withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.hourglass_bottom,
                            color: Color(0xFFE67E00), size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Approved! Waiting for the listing owner to schedule a meetup.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF3D1B00),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: () {
                      final meetup = _existingMeetup!;
                      Navigator.of(context).pop();
                      showConfirmMeetupSheet(
                        context,
                        meetup: meetup,
                        onResponded: widget.onReviewed,
                      );
                    },
                    icon: const Icon(Icons.event_available),
                    label: const Text(
                      'View & Confirm Meetup',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE67E00),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
              ],
            ] else if (isReceivedForMyPet && isPending) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _busy ? null : () => _review('Rejected'),
                      child: const Text('Reject', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: canApprove ? const Color(0xFF2E7D32) : Colors.grey,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _busy || !canApprove ? null : () => _review('Approved'),
                      child: _busy
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CupertinoActivityIndicator(color: Colors.white, radius: 9),
                            )
                          : const Text('Approve', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Center(
                child: Text(
                  'Application is $statusDisplay',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: statusDisplay == 'Approved' ? const Color(0xFF2E7D32) : Colors.red,
                  ),
                ),
              ),
              if (isReceivedForMyPet && isApproved) ...[
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    if (_existingMeetup != null) {
                      showScheduleMeetupSheet(
                        context,
                        existingMeetup: _existingMeetup,
                        onSuccess: widget.onReviewed,
                      );
                    } else {
                      showScheduleMeetupSheet(
                        context,
                        initialApplication: app,
                        onSuccess: widget.onReviewed,
                      );
                    }
                  },
                  icon: Icon(_existingMeetup != null
                      ? Icons.edit_calendar
                      : Icons.event_available),
                  label: Text(
                    _existingMeetup != null
                        ? 'View / Reschedule Meetup'
                        : 'Schedule Meetup',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _existingMeetup != null
                        ? const Color(0xFF3D1B00)
                        : const Color(0xFFE67E00),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _infoField(String label, String value, {bool isStatus = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF8D6E63), fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              color: isStatus
                  ? (value == 'Approved' ? const Color(0xFF2E7D32) : const Color(0xFF5D1F00))
                  : const Color(0xFF2E1500),
              fontWeight: isStatus ? FontWeight.bold : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
