import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../models/response_models/pet_response.dart';
import '../services/pet_photo_download.dart';
import '../services/dialog_service.dart';
import '../helpers/locator.dart';

class PetPhotoDownloadButton extends StatefulWidget {
  final PetResponse pet;
  const PetPhotoDownloadButton({super.key, required this.pet});
  @override
  State<PetPhotoDownloadButton> createState() => _PetPhotoDownloadButtonState();
}

class _PetPhotoDownloadButtonState extends State<PetPhotoDownloadButton> {
  bool busy = false;
  Future<void> download() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final saved = await downloadPetPhoto(widget.pet);
      if (!mounted) return;
      locator<IDialogService>().showCustomPetDialog(saved == null
          ? 'Image download started. Check your browser downloads.'
          : 'Image saved to $saved');
    } catch (error) {
      if (!mounted) return;
      final message = error is StateError
          ? error.message.toString()
          : 'Could not download the photo. Check your connection and try again.';
      locator<IDialogService>().showCustomPetDialog(message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!supportsPetPhotoDownload ||
        !widget.pet.isAvailable ||
        (widget.pet.image?.isEmpty ?? true)) {
      return const SizedBox.shrink();
    }
    return IconButton.filledTonal(
        tooltip: 'Download pet photo',
        onPressed: busy ? null : download,
        icon: busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CupertinoActivityIndicator(
                  radius: 9,
                  color: Color(0xFF3E2723),
                ),
              )
            : const Icon(Icons.download));
  }
}
