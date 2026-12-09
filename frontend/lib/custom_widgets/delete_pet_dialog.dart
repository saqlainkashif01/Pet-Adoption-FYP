import 'package:flutter/material.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/viewModel/pet_view_model.dart';

const Color kDeleteAccentColor = Color(0xFFB33A3A);

Future<bool> confirmAndDeletePetListing(
  BuildContext context,
  PetResponse pet, {
  bool closeModalOnSuccess = false,
}) async {
  final petId = pet.petId?.trim() ?? '';
  if (petId.isEmpty) return false;

  final petName =
      (pet.name != null && pet.name!.trim().isNotEmpty) ? pet.name!.trim() : 'this pet';
  final messenger = ScaffoldMessenger.maybeOf(context);

  final deleted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      bool isDeleting = false;
      String? errorMessage;

      return StatefulBuilder(
        builder: (ctx, setState) {
          return AlertDialog(
            backgroundColor: const Color(0xFFFAF6F0),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: const Row(
              children: [
                Icon(
                  Icons.delete_outline_rounded,
                  color: kDeleteAccentColor,
                  size: 24,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Delete Pet Listing?',
                    style: TextStyle(
                      color: Color(0xFF3D1B00),
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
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
                  'Are you sure you want to permanently delete $petName? Any pending adoption requests or meetups for this pet will also be removed.',
                  style: const TextStyle(
                    color: Color(0xFF3D1B00),
                    fontSize: 14.5,
                    height: 1.4,
                  ),
                ),
                if (errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: kDeleteAccentColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: kDeleteAccentColor.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      errorMessage!,
                      style: const TextStyle(
                        color: kDeleteAccentColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: isDeleting
                    ? null
                    : () => Navigator.of(dialogContext).pop(false),
                child: const Text(
                  'Cancel',
                  style: TextStyle(
                    color: Color(0xFF3D1B00),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: isDeleting
                    ? null
                    : () async {
                        setState(() {
                          isDeleting = true;
                          errorMessage = null;
                        });
                        final res =
                            await locator<PetViewModel>().deletePetListing(petId);
                        if (!dialogContext.mounted) return;
                        if (res.success) {
                          Navigator.of(dialogContext).pop(true);
                        } else {
                          setState(() {
                            isDeleting = false;
                            errorMessage = res.message;
                          });
                        }
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: kDeleteAccentColor,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                ),
                icon: isDeleting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                label: Text(
                  isDeleting ? 'Deleting...' : 'Delete Listing',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        },
      );
    },
  );

  if (deleted == true) {
    if (closeModalOnSuccess && context.mounted) {
      Navigator.of(context).pop(true);
    }
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Pet listing deleted'),
        backgroundColor: Color(0xFF3D1B00),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return true;
  }

  return false;
}
