import 'package:flutter/material.dart';
import '../helpers/locator.dart';
import '../services/global_service.dart';
import '../models/message.dart';
import '../models/response_models/user_verification.dart';
import '../services/api_service.dart';
import '../services/dialog_service.dart';
import '../services/navigation_service.dart';

class IdentityVerificationHelper {
  static const String statusVerified = 'verified';
  static const String statusPending = 'pending';
  static const String statusRejected = 'rejected';
  static const String statusUnverified = 'unverified';

  static const String petListingUnverifiedTitle = 'Complete Profile Verification';
  static const String petListingUnverifiedMessage =
      "Please complete your identity verification before uploading a pet photo or listing a pet. Once verified, you won't need to verify again across Donor and Adopter modes.";
  static const String petListingUnverifiedAction = 'Complete Verification';

  static const String petListingPendingTitle = 'Verification Under Review';
  static const String petListingPendingMessage =
      "Your profile verification has been submitted and is waiting for Admin approval. You will be able to upload photos and list pets as soon as it is verified.";

  static String normalizeStatus(String? rawStatus) {
    if (rawStatus == null) return statusUnverified;
    final s = rawStatus.trim().toLowerCase();
    if (s == 'approved' || s == 'verified' || s == 'valid' || s == 'done') {
      return statusVerified;
    }
    if (s == 'pending') {
      return statusPending;
    }
    if (s == 'rejected') {
      return statusRejected;
    }
    return statusUnverified;
  }

  static bool isVerified(String? rawStatus) {
    return normalizeStatus(rawStatus) == statusVerified;
  }

  static Future<String> fetchUnifiedStatus(
      String userId, IAPIService apiService) async {
    final user = locator.isRegistered<GlobalService>()
        ? locator<GlobalService>().getuser()
        : null;
    if (user != null && user.userId == userId) {
      final userStatus = normalizeStatus(user.verificationStatus);
      if (userStatus == statusVerified) {
        return statusVerified;
      }
    }
    try {
      final res = await apiService
          .getUserVerificationByUserId(UserVerification(userId: userId));
      if (res.errorCode == 'PA0004' && res.data != null) {
        final uv = res.dataAs(UserVerification.fromJson);
        return normalizeStatus(uv.verificationStatus);
      }
    } catch (_) {}
    if (user != null && user.userId == userId && user.verificationStatus != null) {
      return normalizeStatus(user.verificationStatus);
    }
    return statusUnverified;
  }

  static Future<bool> checkDonorMeetupGate({
    required String userId,
    required IAPIService apiService,
    required IDialogService dialogService,
    required NavigationService navigationService,
    dynamic userData,
  }) async {
    final status = await fetchUnifiedStatus(userId, apiService);

    if (status == statusVerified) {
      return true;
    }

    if (status == statusPending) {
      await dialogService.showCustomPetDialog(
        "Your identity verification is currently under Admin review. You can schedule meetups once it is approved.",
      );
      return false;
    }

    // Unverified or rejected
    final proceed = await dialogService.showAlertDialog(Message(
      title: 'Identity Verification Required',
      description:
          "Please verify your identity once before scheduling your first meetup with an adopter. Once approved, you won't need to verify again when switching between Donor and Adopter modes.",
      okText: 'Verify Identity',
      cancelText: 'Cancel',
    ));

    if (proceed) {
      await navigationService.pushNamed(
        Routes.userverification,
        data: {
          'userId': userId,
          'user': userData,
        },
        args: TransitionType.slideBottom,
      );
    }
    return false;
  }

  static Future<bool> showDonorPetVerificationDialog({
    required BuildContext context,
    required String status,
    required NavigationService navigationService,
    String? userId,
    dynamic userData,
  }) async {
    final normalized = normalizeStatus(status);
    if (normalized == statusVerified) {
      return true;
    }

    if (normalized == statusPending) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const Key('pet_verification_dialog'),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text(
            petListingPendingTitle,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: const Text(petListingPendingMessage),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return false;
    }

    // Unverified or rejected
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('pet_verification_dialog'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          petListingUnverifiedTitle,
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(petListingUnverifiedMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            key: const Key('dialog_complete_verification_btn'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5D1F00),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(petListingUnverifiedAction),
          ),
        ],
      ),
    );

    if (proceed == true) {
      await navigationService.pushNamed(
        Routes.userverification,
        data: {
          'userId': userId,
          'user': userData,
        },
        args: TransitionType.slideBottom,
      );
    }
    return false;
  }

  static String formatStatusLabel(String normalizedStatus) {
    switch (normalizedStatus) {
      case statusVerified:
        return 'Verified';
      case statusPending:
        return 'Pending Review';
      case statusRejected:
        return 'Rejected';
      case statusUnverified:
      default:
        return 'Unverified';
    }
  }

  static Color getStatusColor(String normalizedStatus) {
    switch (normalizedStatus) {
      case statusVerified:
        return Colors.green.shade700;
      case statusPending:
        return Colors.orange.shade800;
      case statusRejected:
        return Colors.red.shade700;
      case statusUnverified:
      default:
        return Colors.grey.shade600;
    }
  }
}
