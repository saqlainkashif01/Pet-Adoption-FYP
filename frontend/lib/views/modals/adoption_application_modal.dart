import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../helpers/locator.dart';
import '../../services/api_service.dart';
import '../../services/dialog_service.dart';
import '../../services/navigation_service.dart';

class AdoptionApplicationModal extends StatefulWidget {
  final String petId;
  final String petName;
  final String? petImage;

  const AdoptionApplicationModal({
    super.key,
    required this.petId,
    required this.petName,
    this.petImage,
  });

  @override
  State<AdoptionApplicationModal> createState() =>
      _AdoptionApplicationModalState();
}

class _AdoptionApplicationModalState extends State<AdoptionApplicationModal> {
  final _formKey = GlobalKey<FormState>();
  final _professionController = TextEditingController();
  final _reasonController = TextEditingController();
  final _experienceController = TextEditingController();
  String _livingEnvironment = 'House with Yard';

  bool _submitting = false;

  final List<String> _environments = [
    'House with Yard',
    'Apartment / Flat',
    'Townhouse / Condo',
    'Farm / Rural Property',
    'Shared Accommodation',
  ];

  @override
  void dispose() {
    _professionController.dispose();
    _reasonController.dispose();
    _experienceController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    try {
      final api = locator<IAPIService>();
      final dialog = locator<IDialogService>();
      final nav = locator<NavigationService>();

      final res = await api.applyForAdoption(
        petId: widget.petId,
        profession: _professionController.text.trim(),
        reason: _reasonController.text.trim(),
        experience: _experienceController.text.trim().isNotEmpty
            ? _experienceController.text.trim()
            : null,
        livingEnvironment: _livingEnvironment,
      );

      if (res.errorCode == 'PA0004' && res.data is Map) {
        final data = res.data as Map<String, dynamic>;
        final status = data['status']?.toString() ?? '';
        final isKycVerified = data['is_kyc_verified'] == true;

        if (!mounted) return;
        Navigator.of(context).pop(true);

        if (!isKycVerified || status == 'Pending Identity Verification') {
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

              // Profession
              TextFormField(
                controller: _professionController,
                decoration: InputDecoration(
                  labelText: 'Profession / Occupation *',
                  hintText: 'e.g. Software Engineer, Teacher, Student',
                  filled: true,
                  fillColor: Colors.white,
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
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter your profession';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Reason for adopting
              TextFormField(
                controller: _reasonController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Reason for Adopting *',
                  hintText: 'Why do you want to adopt this pet?',
                  filled: true,
                  fillColor: Colors.white,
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
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please explain your reason for adopting';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Previous pet experience
              TextFormField(
                controller: _experienceController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Previous Pet Experience (Optional)',
                  hintText: 'e.g. Owned dogs for 5 years, familiar with diet/vet care',
                  filled: true,
                  fillColor: Colors.white,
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
                ),
              ),
              const SizedBox(height: 14),

              // Living Environment Dropdown
              DropdownButtonFormField<String>(
                value: _livingEnvironment,
                decoration: InputDecoration(
                  labelText: 'Living Environment *',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFFFE0B2)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFFFE0B2)),
                  ),
                ),
                items: _environments.map((env) {
                  return DropdownMenuItem(
                    value: env,
                    child: Text(env, style: const TextStyle(fontSize: 14)),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _livingEnvironment = val);
                },
              ),
              const SizedBox(height: 22),

              // Submit Button
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5D1F00),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: _submitting ? null : _submit,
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
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
  final VoidCallback? onReviewed;

  const AdoptionReviewModal({
    super.key,
    required this.application,
    this.onReviewed,
  });

  @override
  State<AdoptionReviewModal> createState() => _AdoptionReviewModalState();
}

class _AdoptionReviewModalState extends State<AdoptionReviewModal> {
  bool _busy = false;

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

  @override
  Widget build(BuildContext context) {
    final app = widget.application;
    final petName = app['pet_name'] ?? 'Pet';
    final adopterName = app['adopter_name'] ?? 'Adopter';
    final profession = app['profession'] ?? 'Not specified';
    final reason = app['reason'] ?? 'Not specified';
    final experience = app['experience'] ?? 'None mentioned';
    final livingEnv = app['living_environment'] ?? 'Standard';
    final status = app['status'] ?? 'Pending Owner Approval';
    final compatibility = app['compatibility_score'];
    final isKycVerified = app['is_kyc_verified'] == true;

    final canApprove = isKycVerified && status == 'Pending Owner Approval';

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
                      const Text(
                        'Adoption Application Review',
                        style: TextStyle(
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

            // 6-D Compatibility Score & KYC Badges
            Row(
              children: [
                if (compatibility != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFF81C784)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.auto_awesome, color: Color(0xFF2E7D32), size: 16),
                        const SizedBox(width: 4),
                        Text(
                          'Compatibility: $compatibility%',
                          style: const TextStyle(
                            color: Color(0xFF2E7D32),
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(width: 8),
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
                        isKycVerified ? 'CNIC Verified' : 'KYC Pending',
                        style: TextStyle(
                          color: isKycVerified ? const Color(0xFF2E7D32) : const Color(0xFFEF6C00),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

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
                  _infoField('Application Status', status, isStatus: true),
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
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, color: Color(0xFFEF6C00), size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Adopter identity (CNIC) must be Admin-verified before you can approve this application.',
                        style: TextStyle(fontSize: 12, color: Color(0xFF5D4037)),
                      ),
                    ),
                  ],
                ),
              ),

            // Decision Buttons
            if (status == 'Pending Owner Approval') ...[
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
                  'Application is $status',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: status == 'Approved' ? const Color(0xFF2E7D32) : Colors.red,
                  ),
                ),
              ),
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
