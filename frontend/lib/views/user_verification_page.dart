import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../custom_widgets/app_network_image.dart';
import '../helpers/local_image.dart';
import '../models/response_models/meetup.dart';
import '../models/response_models/user_verification.dart';
import '../viewModel/user_verification_view_model.dart';
import '../helpers/locator.dart';
import '../services/dialog_service.dart';
import '../services/global_service.dart';

class UserVerificationPage extends StatefulWidget {
  final Meetup? meetup;
  final String? userId;
  const UserVerificationPage({super.key, this.meetup, this.userId});
  @override
  State<UserVerificationPage> createState() => _UserVerificationPageState();
}

class _UserVerificationPageState extends State<UserVerificationPage> {
  final address = TextEditingController();
  final orgNameController = TextEditingController();
  bool isRescuer = false;

  String? get effectiveUserId {
    if (widget.userId != null) return widget.userId;
    final currentUserId = locator<GlobalService>().getuser()?.userId;
    final isAdmin =
        locator<GlobalService>().getuser()?.role?.toLowerCase() == 'admin';
    if (isAdmin) {
      return widget.meetup?.adopterId ?? widget.meetup?.userId ?? currentUserId;
    }
    return currentUserId;
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      if (!mounted) return;
      final vm = context.read<UserVerificationViewModel>();
      await vm.loadOwn(effectiveUserId);
      if (mounted) {
        address.text = vm.own?.address ?? '';
        setState(() {
          isRescuer = vm.own?.isRescuer ?? false;
          orgNameController.text = vm.own?.organizationName ?? '';
        });
      }
    });
  }

  @override
  void dispose() {
    address.dispose();
    orgNameController.dispose();
    super.dispose();
  }

  Widget photo(String title, String? local, String? remote,
          void Function(String) selected) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        SizedBox(
            height: 180,
            width: double.infinity,
            child: local != null
                ? Image(image: localImageProvider(local), fit: BoxFit.contain)
                : (remote != null && remote.trim().isNotEmpty)
                    ? AppNetworkImage(imageUrl: remote, fit: BoxFit.contain)
                    : const Center(child: Text('No image selected'))),
        OutlinedButton.icon(
            onPressed: context.read<UserVerificationViewModel>().submitting
                ? null
                : () async {
                    final image = await ImagePicker()
                        .pickImage(source: ImageSource.gallery);
                    if (image != null && mounted) selected(image.path);
                  },
            icon: const Icon(Icons.upload),
            label: Text('Upload $title')),
        const SizedBox(height: 16),
      ]);

  Future<void> _reviewIdentity(BuildContext context,
      UserVerificationViewModel vm, bool approved) async {
    final controller = TextEditingController();
    final route = DialogRoute<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title:
            Text(approved ? 'Approve this identity?' : 'Reject this identity?'),
        content: approved
            ? const Text(
                'Check both CNIC sides and the submitted address before approving.')
            : TextField(
                controller: controller,
                maxLength: 500,
                decoration:
                    const InputDecoration(labelText: 'Rejection reason'),
              ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm')),
        ],
      ),
    );
    final confirmed = await Navigator.of(context).push(route);
    await route.completed;
    final reason = controller.text.trim();
    controller.dispose();
    if (confirmed != true || !mounted) return;
    final success = await vm.reviewVerification(
        vm.own!.verificationId!, approved, reason, effectiveUserId);
    if (success && mounted) {
      locator<IDialogService>().showCustomPetDialog(
        approved
            ? 'Identity approved successfully.'
            : 'Identity rejected.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<UserVerificationViewModel>();
    final isAdmin =
        locator<GlobalService>().getuser()?.role?.toLowerCase() == 'admin';

    final rawStatus = vm.own?.verificationStatus?.trim().toLowerCase();
    String statusText;
    if (rawStatus == 'pending') {
      statusText = 'Status: Pending Admin Review';
    } else if (rawStatus == 'approved' || rawStatus == 'verified') {
      statusText = 'Status: Verified';
    } else if (rawStatus == 'rejected') {
      statusText = 'Status: Rejected — please update and resend';
    } else {
      statusText = 'Status: Not submitted';
    }

    final hasSubmission = vm.own != null &&
        (rawStatus == 'pending' ||
            rawStatus == 'approved' ||
            rawStatus == 'verified' ||
            rawStatus == 'rejected');
    final submitButtonLabel = vm.submitting
        ? 'Submitting...'
        : (hasSubmission
            ? 'Update & Resend Verification'
            : 'Apply for verification');

    return Scaffold(
        appBar: AppBar(title: const Text('My identity verification')),
        body: SafeArea(
            child: vm.loadingOwn
                ? const Center(child: CircularProgressIndicator())
                : ListView(padding: const EdgeInsets.all(20), children: [
                    const Text(
                        'Only you and administrators can view these identity documents. Submit your own address and both sides of your CNIC.'),
                    const SizedBox(height: 8),
                    Text(statusText,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (vm.own?.rejectionReason != null &&
                        vm.own!.rejectionReason!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('Review: ${vm.own!.rejectionReason}',
                            style: const TextStyle(color: Colors.red)),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                        enabled: !vm.submitting,
                        controller: address,
                        maxLength: 500,
                        decoration: const InputDecoration(
                            labelText: 'Your full address')),
                    Card(
                      color: const Color(0xFFFFF8EE),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(color: Colors.brown.shade200),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Register as Verified Rescuer / Animal Shelter',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              subtitle: const Text(
                                'Grants authority to claim, rescue, and list stray animals for adoption.',
                                style: TextStyle(fontSize: 12),
                              ),
                              value: isRescuer,
                              activeColor: const Color(0xFFFF7700),
                              onChanged: vm.submitting
                                  ? null
                                  : (val) {
                                      setState(() => isRescuer = val);
                                    },
                            ),
                            if (isRescuer) ...[
                              const SizedBox(height: 8),
                              TextField(
                                enabled: !vm.submitting,
                                controller: orgNameController,
                                maxLength: 150,
                                decoration: const InputDecoration(
                                  labelText: 'Shelter / Organization Name (optional)',
                                  hintText: 'e.g., Lahore Animal Rescue / TWS',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    photo('CNIC front', vm.cnicpath, vm.own?.cnicPic, (p) {
                      vm.cnicpath = p;
                      vm.notifyListeners();
                    }),
                    photo('CNIC back', vm.cnicBackPath, vm.own?.cnicBackPic,
                        (p) {
                      vm.cnicBackPath = p;
                      vm.notifyListeners();
                    }),
                    photo('Proof of residence (optional)', vm.billImage,
                        vm.own?.proofOfResidence, (p) {
                      vm.billImage = p;
                      vm.notifyListeners();
                    }),
                    if (vm.error != null)
                      Text(vm.error!,
                          style: const TextStyle(color: Colors.red)),
                    FilledButton(
                        onPressed: vm.submitting
                            ? null
                            : () async {
                                final saved = await vm.addUserVerification(
                                    widget.meetup,
                                    UserVerification(
                                        address: address.text.trim(),
                                        isRescuer: isRescuer,
                                        organizationName: orgNameController.text.trim().isNotEmpty
                                            ? orgNameController.text.trim()
                                            : null),
                                    effectiveUserId);
                                if (saved && context.mounted) {
                                  locator<IDialogService>().showCustomPetDialog(
                                      'Verification submitted successfully. Awaiting administrator review.');
                                }
                              },
                        child: Text(submitButtonLabel)),
                    if (isAdmin && vm.own?.verificationId != null) ...[
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 8),
                      const Text(
                        'Administrator Review',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                  backgroundColor: Colors.green),
                              onPressed: vm.submitting
                                  ? null
                                  : () => _reviewIdentity(context, vm, true),
                              child: const Text('Approve'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.red),
                              onPressed: vm.submitting
                                  ? null
                                  : () => _reviewIdentity(context, vm, false),
                              child: const Text('Reject'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ])));
  }
}
