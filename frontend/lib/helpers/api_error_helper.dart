import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/error_models/error_reponse.dart';
import 'package:petadoption/viewModel/home_view_model.dart';
import 'package:petadoption/viewModel/my_pets_view_model.dart';

class PetSubmissionResult {
  final bool success;
  final String message;
  final String? petId;

  const PetSubmissionResult({
    required this.success,
    required this.message,
    this.petId,
  });
}

String extractApiErrorMessage(
  dynamic data, {
  String fallback = 'Request failed. Please check your details and try again.',
}) {
  if (data is Map) {
    final msg = data['message']?.toString().trim();
    if (msg != null && msg.isNotEmpty) return msg;
  } else if (data is ErrorResponse) {
    final msg = data.message?.trim();
    if (msg != null && msg.isNotEmpty) return msg;
  } else if (data is String) {
    final trimmed = data.trim();
    if (trimmed.isNotEmpty) {
      if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map && decoded['message'] != null) {
            final msg = decoded['message'].toString().trim();
            if (msg.isNotEmpty) return msg;
          }
        } catch (_) {}
      }
      return trimmed;
    }
  }
  return fallback;
}

Future<void> refreshDonorPetLists() async {
  if (locator.isRegistered<MyPetsViewModel>()) {
    await locator<MyPetsViewModel>().fetchMyPets();
  }
  if (locator.isRegistered<HomeViewModel>()) {
    await locator<HomeViewModel>().getPets();
  }
}

Future<void> showSubmissionErrorDialog(
  BuildContext context,
  String message, {
  String title = 'Could not save pet',
}) async {
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: const Color(0xFFFFF8F2),
      title: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: Colors.red.shade700),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: Colors.brown.shade900,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ],
      ),
      content: Text(
        message,
        style: TextStyle(color: Colors.brown.shade800, fontSize: 15, height: 1.35),
      ),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF8B3314),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

void showSubmissionSuccessSnackBar(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
}
