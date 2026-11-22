import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/pet_discovery_service.dart';

class BreedRecognitionPanel extends StatefulWidget {
  final String? currentPhotoPath;
  final ValueChanged<String>? onPhotoSelected;
  final Future<void> Function(Map<String, dynamic>, Map<String, dynamic>)?
      onConfirm;
  const BreedRecognitionPanel(
      {super.key, this.onPhotoSelected, this.onConfirm, this.currentPhotoPath});
  @override
  State<BreedRecognitionPanel> createState() => _BreedRecognitionPanelState();
}

class _BreedRecognitionPanelState extends State<BreedRecognitionPanel> {
  bool busy = false;
  String? error;
  Map<String, dynamic>? result;
  String? analysedPath;
  @override
  void didUpdateWidget(covariant BreedRecognitionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onPhotoSelected != null &&
        widget.currentPhotoPath != analysedPath) {
      result = null;
      error = null;
    }
  }

  Future<void> pick() async {
    final photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 90);
    if (photo == null || !mounted) return;
    analysedPath = photo.path;
    widget.onPhotoSelected?.call(photo.path);
    setState(() {
      busy = true;
      error = null;
      result = null;
    });
    try {
      final value = await PetDiscoveryService.recognize(photo);
      if (mounted &&
          (widget.onPhotoSelected == null ||
              widget.currentPhotoPath == analysedPath)) {
        setState(() => result = value);
      }
    } catch (e, stack) {
      debugPrint('❌ BreedRecognitionPanel error: $e');
      debugPrint('Stack trace: $stack');
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final candidates =
        (result?['candidates'] as List? ?? []).cast<Map<String, dynamic>>();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Explore breed suggestions',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          const Text(
              'Upload a clear photo of one pet. Supports 37 cat/dog breeds and a limited set of bird species. Mixed ancestry cannot be confirmed from a photo.'),
          const SizedBox(height: 8),
          FilledButton.icon(
              onPressed: busy ? null : pick,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text(
                  busy ? 'Analysing photo…' : 'Choose photo & check breed')),
          if (busy)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: CupertinoActivityIndicator(
                  radius: 14,
                  color: Color(0xFF3E2723),
                ),
              ),
            ),
          if (error != null)
            Text(error!, style: const TextStyle(color: Colors.deepOrange)),
          if (result != null) ...[
            Text(
                result!['status'] == 'suggested'
                    ? 'Possible matches — please confirm'
                    : 'Uncertain / unsupported breed',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(result!['note'] as String? ?? ''),
            for (final candidate in candidates)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(candidate['label'] as String),
                subtitle: Text(
                    '${candidate['species']} · model score ${((candidate['score'] as num) * 100).toStringAsFixed(1)}%'),
                trailing: widget.onConfirm == null
                    ? null
                    : TextButton(
                        onPressed: busy
                            ? null
                            : () async {
                                setState(() => busy = true);
                                try {
                                  await widget.onConfirm!(candidate, result!);
                                } catch (e) {
                                  if (mounted) {
                                    setState(() => error = e
                                        .toString()
                                        .replaceFirst('Exception: ', ''));
                                  }
                                } finally {
                                  if (mounted) setState(() => busy = false);
                                }
                              },
                        child: const Text('Select'),
                      ),
              ),
            const Text(
                'Model scores are not verified probabilities. You can select or correct the breed manually.'),
          ],
        ]),
      ),
    );
  }
}
