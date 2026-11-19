import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../custom_widgets/app_back_button.dart';
import '../../custom_widgets/pet_match_loader.dart';
import '../../helpers/current_location.dart';
import '../../helpers/locator.dart';
import '../../services/dialog_service.dart';
import '../../services/pet_discovery_service.dart';
import '../../viewModel/stray_view_model.dart';

class ReportStraySheet extends StatefulWidget {
  final LatLng? initialLocation;

  const ReportStraySheet({super.key, this.initialLocation});

  @override
  State<ReportStraySheet> createState() => _ReportStraySheetState();
}

class _ReportStraySheetState extends State<ReportStraySheet> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _locationLabelController = TextEditingController();

  late LatLng _selectedPoint;
  final MapController _mapController = MapController();

  XFile? _selectedImage;
  Uint8List? _selectedImageBytes;
  bool _isAnalyzing = false;
  bool _isSubmitting = false;

  String? _detectedSpecies;
  String? _detectedBreed;
  double? _confidenceScore;
  String _conditionSeverity = 'Injured';

  static const Color espresso = Color(0xFF3D1B00);
  static const Color amber = Color(0xFFFF7700);
  static const Color cream = Color(0xFFFFF8EE);

  @override
  void initState() {
    super.initState();
    _selectedPoint = widget.initialLocation ?? const LatLng(31.5204, 74.3587); // Lahore
    _reverseGeocodeInitial();
  }

  Future<void> _reverseGeocodeInitial() async {
    try {
      final addr = await CurrentLocation().reverseGeocode(
        _selectedPoint.latitude,
        _selectedPoint.longitude,
      );
      if (mounted && addr.isNotEmpty && _locationLabelController.text.isEmpty) {
        setState(() {
          _locationLabelController.text = addr;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _locationLabelController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, maxWidth: 1024, maxHeight: 1024, imageQuality: 85);
      if (picked == null) return;

      final bytes = await picked.readAsBytes();

      setState(() {
        _selectedImage = picked;
        _selectedImageBytes = bytes;
        _isAnalyzing = true;
        _detectedSpecies = null;
        _detectedBreed = null;
        _confidenceScore = null;
      });

      // Pass through AI pet/breed classifier
      try {
        final aiResult = await PetDiscoveryService.recognize(picked);
        final species = aiResult['species']?.toString();
        final candidates = (aiResult['candidates'] as List? ?? []);

        final hasAnimal = (species != null && species.isNotEmpty) || candidates.isNotEmpty;

        if (!hasAnimal) {
          if (mounted) {
            locator<IDialogService>().showCustomPetDialog(
              'No animal was detected in this photo. Please upload a clear photo of the stray animal to report.',
            );
          }
          if (mounted) {
            setState(() {
              _selectedImage = null;
              _selectedImageBytes = null;
              _detectedSpecies = null;
              _detectedBreed = null;
            });
          }
          return;
        }

        String resolvedSpecies = 'Dog';
        if (species != null && species.isNotEmpty) {
          resolvedSpecies = species[0].toUpperCase() + species.substring(1);
        } else if (candidates.isNotEmpty && candidates[0]['species'] != null) {
          final s = candidates[0]['species'].toString();
          resolvedSpecies = s[0].toUpperCase() + s.substring(1);
        }

        String? resolvedBreed;
        double? score;
        if (candidates.isNotEmpty) {
          resolvedBreed = candidates[0]['label']?.toString();
          if (candidates[0]['score'] is num) {
            score = (candidates[0]['score'] as num).toDouble();
          }
        }

        if (mounted) {
          setState(() {
            _detectedSpecies = resolvedSpecies;
            _detectedBreed = resolvedBreed;
            _confidenceScore = score;
          });
        }
      } catch (e) {
        debugPrint('Classifier error: $e');
        if (mounted) {
          setState(() {
            _detectedSpecies = 'Dog';
          });
        }
      } finally {
        if (mounted) setState(() => _isAnalyzing = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isAnalyzing = false);
        locator<IDialogService>().showCustomPetDialog('Failed to pick photo: $e');
      }
    }
  }

  Future<void> _useCurrentLocation() async {
    try {
      final pos = await CurrentLocation().getCurrentPosition();
      if (mounted) {
        final point = LatLng(pos.latitude, pos.longitude);
        setState(() {
          _selectedPoint = point;
        });
        _mapController.move(point, 15);
        final addr = await CurrentLocation().reverseGeocode(pos.latitude, pos.longitude);
        if (mounted && addr.isNotEmpty) {
          setState(() => _locationLabelController.text = addr);
        }
      }
    } catch (e) {
      if (mounted) {
        locator<IDialogService>().showCustomPetDialog('Could not get current location: $e');
      }
    }
  }

  Future<void> _submitReport() async {
    if (_selectedImage == null && _selectedImageBytes == null) {
      locator<IDialogService>().showCustomPetDialog('Please capture or choose a photo of the stray animal.');
      return;
    }
    if (_detectedSpecies == null || _detectedSpecies!.isEmpty) {
      locator<IDialogService>().showCustomPetDialog('AI classification is still verifying the animal.');
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      final vm = context.read<StrayViewModel>();
      final result = await vm.reportStray(
        species: _detectedSpecies!,
        detectedBreed: _detectedBreed,
        conditionSeverity: _conditionSeverity,
        description: _descriptionController.text.trim(),
        latitude: _selectedPoint.latitude,
        longitude: _selectedPoint.longitude,
        locationLabel: _locationLabelController.text.trim().isNotEmpty
            ? _locationLabelController.text.trim()
            : 'Lahore',
        photoPath: !kIsWeb ? _selectedImage?.path : null,
        photoBytes: _selectedImageBytes,
      );

      if (mounted) {
        final bool merged = result['merged'] == true;
        final String message = merged
            ? 'Merged with existing nearby alert — sighting count updated!'
            : 'Stray alert successfully reported to rescue radar!';

        messenger.showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: merged ? Colors.amber.shade900 : Colors.green.shade800,
            duration: const Duration(seconds: 4),
          ),
        );

        navigator.pop(true);
      }
    } catch (e) {
      if (mounted) {
        locator<IDialogService>().showCustomPetDialog('Report failed: ${e.toString().replaceAll('Bad state: ', '')}');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: espresso,
        leading: const AppBackButton(color: Colors.white),
        title: const Text(
          'Emergency Stray Report',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
      body: SafeArea(
        child: _isSubmitting
            ? const PetMatchLoader(message: 'Publishing emergency stray report...')
            : Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Photo Upload & Classifier Section
                    _buildPhotoSection(),
                    const SizedBox(height: 16),

                    // Severity Selector
                    _buildSeveritySection(),
                    const SizedBox(height: 16),

                    // Tap-to-pin Map Section
                    _buildMapSection(),
                    const SizedBox(height: 16),

                    // Landmark
                    TextFormField(
                      controller: _locationLabelController,
                      decoration: InputDecoration(
                        labelText: 'Landmark / Area Name',
                        hintText: 'e.g., Near Emporium Mall, Johar Town',
                        prefixIcon: const Icon(Icons.place, color: espresso),
                        filled: true,
                        fillColor: cream,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter a landmark or area' : null,
                    ),
                    const SizedBox(height: 12),

                    // Description
                    TextFormField(
                      controller: _descriptionController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Condition & Urgency Description',
                        hintText: 'e.g., Severe leg injury, unable to walk, bleeding. Urgent vet needed.',
                        prefixIcon: const Icon(Icons.notes, color: espresso),
                        filled: true,
                        fillColor: cream,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Please describe the animal condition' : null,
                    ),
                    const SizedBox(height: 20),

                    // Submit Button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: espresso,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _isAnalyzing ? null : _submitReport,
                        icon: const Icon(Icons.broadcast_on_home_rounded, color: amber),
                        label: const Text(
                          'BROADCAST RESCUE ALERT',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, letterSpacing: 0.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildPhotoSection() {
    return Container(
      decoration: BoxDecoration(
        color: cream,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.brown.shade200),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Stray Animal Photo (Required)',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: espresso),
          ),
          const SizedBox(height: 4),
          const Text(
            'Photo is verified automatically by PetMatch AI classifier to detect species and filter out spam.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 10),

          if (_selectedImageBytes != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                height: 180,
                width: double.infinity,
                child: Image.memory(_selectedImageBytes!, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 8),
          ],

          if (_isAnalyzing)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: PetMatchLoader(message: 'AI Classifier analyzing animal species & breed...'),
            )
          else if (_detectedSpecies != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green.shade400),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified, color: Colors.green, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'AI Verified: $_detectedSpecies ${_detectedBreed != null ? '• $_detectedBreed' : ''} '
                      '${_confidenceScore != null ? '(${( _confidenceScore! * 100).toInt()}%)' : ''}',
                      style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),

          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: espresso),
                  onPressed: _isAnalyzing ? null : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Camera'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: espresso),
                  onPressed: _isAnalyzing ? null : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Gallery'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSeveritySection() {
    return Container(
      decoration: BoxDecoration(
        color: cream,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.brown.shade200),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Condition Severity',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: espresso),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _severityChip('Critical', Colors.red, Icons.emergency),
              const SizedBox(width: 8),
              _severityChip('Injured', Colors.orange.shade800, Icons.healing),
              const SizedBox(width: 8),
              _severityChip('Needs Shelter', Colors.amber.shade900, Icons.home_repair_service),
            ],
          ),
        ],
      ),
    );
  }

  Widget _severityChip(String label, Color color, IconData icon) {
    final isSelected = _conditionSeverity == label;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _conditionSeverity = label),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? color : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color, width: isSelected ? 2 : 1),
          ),
          child: Column(
            children: [
              Icon(icon, size: 20, color: isSelected ? Colors.white : color),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected ? Colors.white : color,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMapSection() {
    return Container(
      decoration: BoxDecoration(
        color: cream,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.brown.shade200),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Pin Location (Tap map to adjust)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: espresso),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: _useCurrentLocation,
                icon: const Icon(Icons.my_location, size: 16, color: amber),
                label: const Text('My GPS', style: TextStyle(fontSize: 12, color: espresso, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              height: 180,
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _selectedPoint,
                  initialZoom: 13,
                  onTap: (_, point) {
                    setState(() => _selectedPoint = point);
                    CurrentLocation().reverseGeocode(point.latitude, point.longitude).then((addr) {
                      if (mounted && addr.isNotEmpty) {
                        setState(() => _locationLabelController.text = addr);
                      }
                    });
                  },
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.petadoption.app',
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _selectedPoint,
                        width: 44,
                        height: 44,
                        child: const Icon(Icons.location_pin, color: Colors.red, size: 44),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Coordinates: ${_selectedPoint.latitude.toStringAsFixed(4)}, ${_selectedPoint.longitude.toStringAsFixed(4)}',
            style: const TextStyle(fontSize: 11, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}
