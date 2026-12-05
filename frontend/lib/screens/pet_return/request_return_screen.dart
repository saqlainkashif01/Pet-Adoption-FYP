import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../custom_widgets/app_back_button.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../custom_widgets/pet_match_loader.dart';
import '../../helpers/locator.dart';
import '../../models/pet_return_model.dart';
import '../../services/pet_return_service.dart';
import 'return_status_tracker_screen.dart';

class RequestReturnScreen extends StatefulWidget {
  final int petId;
  final int? originalAdoptionId;
  final String petName;
  final String species;
  final String breed;
  final String age;
  final String gender;
  final String petImage;
  final String description;
  final String locationLabel;

  const RequestReturnScreen({
    super.key,
    required this.petId,
    this.originalAdoptionId,
    required this.petName,
    required this.species,
    required this.breed,
    required this.age,
    required this.gender,
    required this.petImage,
    this.description = '',
    this.locationLabel = '',
  });

  @override
  State<RequestReturnScreen> createState() => _RequestReturnScreenState();
}

class _RequestReturnScreenState extends State<RequestReturnScreen> {
  final PetReturnService _returnService = locator<PetReturnService>();
  final ImagePicker _picker = ImagePicker();

  // Palette
  static const Color espresso = Color(0xFF3D1B00);
  static const Color darkBrown = Color(0xFF5D1F00);
  static const Color amber = Color(0xFFFF9B04);
  static const Color warmAmber = Color(0xFFFF7700);
  static const Color creamBg = Color(0xFFFDFBF7);

  // Workflow state
  int _currentStep = 1;
  String _selectedOption = 'return_to_donor'; // 'return_to_donor' or 'public_rehoming'
  bool _isSubmitting = false;

  // The 7 Required reasons
  static const List<String> requiredReasons = [
    'Unable to care for the pet',
    'Financial difficulties',
    'Housing restrictions',
    'Family circumstances',
    'Pet compatibility issues',
    'Pet health or behavioral concerns',
    'Other',
  ];

  String _selectedReason = requiredReasons[0];
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _additionalInfoController = TextEditingController();

  // Rehoming Form Controllers (Pre-filled as reference)
  late final TextEditingController _petNameController;
  late final TextEditingController _animalTypeController;
  late final TextEditingController _breedController;
  late final TextEditingController _ageController;
  late final TextEditingController _genderController;
  late final TextEditingController _rehomeDescController;
  final TextEditingController _healthInfoController = TextEditingController();
  final TextEditingController _vaccineInfoController = TextEditingController();
  final TextEditingController _behaviorController = TextEditingController();
  late final TextEditingController _locationController;
  final TextEditingController _requirementsController = TextEditingController();

  // Fresh uploaded photos
  final List<String> _uploadedPhotoUrls = [];
  final List<File> _localPhotoFiles = [];
  bool _isUploadingPhoto = false;

  @override
  void initState() {
    super.initState();
    _petNameController = TextEditingController(text: widget.petName);
    _animalTypeController = TextEditingController(text: widget.species);
    _breedController = TextEditingController(text: widget.breed);
    _ageController = TextEditingController(text: widget.age);
    _genderController = TextEditingController(text: widget.gender);
    _rehomeDescController = TextEditingController(text: widget.description);
    _locationController = TextEditingController(text: widget.locationLabel);
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _additionalInfoController.dispose();
    _petNameController.dispose();
    _animalTypeController.dispose();
    _breedController.dispose();
    _ageController.dispose();
    _genderController.dispose();
    _rehomeDescController.dispose();
    _healthInfoController.dispose();
    _vaccineInfoController.dispose();
    _behaviorController.dispose();
    _locationController.dispose();
    _requirementsController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (file == null) return;

      setState(() => _isUploadingPhoto = true);
      final uploadedUrl = await _returnService.uploadPhoto(file.path);

      if (mounted) {
        setState(() {
          _isUploadingPhoto = false;
          if (uploadedUrl != null && uploadedUrl.isNotEmpty) {
            _uploadedPhotoUrls.add(uploadedUrl);
            _localPhotoFiles.add(File(file.path));
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Failed to upload image. Please try again.'),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingPhoto = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error selecting image: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  void _removePhoto(int index) {
    setState(() {
      _uploadedPhotoUrls.removeAt(index);
      if (index < _localPhotoFiles.length) {
        _localPhotoFiles.removeAt(index);
      }
    });
  }

  Future<void> _submitRequest() async {
    final description = _descriptionController.text.trim();
    if (description.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please provide a short description for your request.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final isPublicRehoming = _selectedOption == 'public_rehoming';

    // Strict safety rule: Public rehoming requires fresh photographs (never reuse old photo URLs)
    if (isPublicRehoming && _uploadedPhotoUrls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mandatory fresh current photographs required for rehoming. Old listing photos cannot be reused.',
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    // Build photos list with photo_type
    final photosList = _uploadedPhotoUrls.map((url) {
      return {
        'photo_url': url,
        'photo_type': isPublicRehoming ? 'rehoming_listing' : 'current_condition',
      };
    }).toList();

    // Build listing_data if Option B
    Map<String, dynamic>? listingData;
    if (isPublicRehoming) {
      listingData = {
        'pet_name': _petNameController.text.trim().isNotEmpty
            ? _petNameController.text.trim()
            : widget.petName,
        'animal_type': _animalTypeController.text.trim().isNotEmpty
            ? _animalTypeController.text.trim()
            : widget.species,
        'category': _animalTypeController.text.trim().isNotEmpty
            ? _animalTypeController.text.trim()
            : widget.species,
        'breed': _breedController.text.trim().isNotEmpty
            ? _breedController.text.trim()
            : widget.breed,
        'age': _ageController.text.trim().isNotEmpty
            ? _ageController.text.trim()
            : widget.age,
        'gender': _genderController.text.trim().isNotEmpty
            ? _genderController.text.trim()
            : widget.gender,
        'description': _rehomeDescController.text.trim().isNotEmpty
            ? _rehomeDescController.text.trim()
            : description,
        'health_info': _healthInfoController.text.trim(),
        'vaccination_info': _vaccineInfoController.text.trim(),
        'behavior_temperament': _behaviorController.text.trim(),
        'current_location': _locationController.text.trim().isNotEmpty
            ? _locationController.text.trim()
            : widget.locationLabel,
        'adoption_requirements': _requirementsController.text.trim(),
      };
    }

    final result = await _returnService.submitReturnRequest(
      petId: widget.petId,
      originalAdoptionId: widget.originalAdoptionId,
      requestType: _selectedOption,
      reason: _selectedReason,
      description: description,
      additionalInfo: _additionalInfoController.text.trim(),
      photos: photosList.isNotEmpty ? photosList : null,
      listingData: listingData,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result['success'] == true && result['data'] is PetReturnRequest) {
      final newReq = result['data'] as PetReturnRequest;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Request submitted successfully!'),
          backgroundColor: const Color(0xFF2E7D32),
        ),
      );

      // Navigate to Return & Rehoming Status Tracker
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ReturnStatusTrackerScreen(initialRequest: newReq),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result['message'] ?? 'Failed to submit request.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: creamBg,
      appBar: AppBar(
        backgroundColor: espresso,
        elevation: 0,
        leading: const AppBackButton(color: Colors.white),
        title: Text(
          _currentStep == 1 ? 'Return / Rehoming Option' : 'Request Details',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: _isSubmitting
          ? const PetMatchLoader(message: 'Submitting your request...')
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPetSummaryCard(),
                  const SizedBox(height: 16),
                  _buildStepIndicator(),
                  const SizedBox(height: 16),
                  if (_currentStep == 1)
                    _buildStepOneOptions()
                  else
                    _buildStepTwoForm(),
                ],
              ),
            ),
    );
  }

  Widget _buildPetSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: espresso.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 65,
              height: 65,
              child: widget.petImage.isNotEmpty
                  ? AppNetworkImage(imageUrl: widget.petImage, fit: BoxFit.cover)
                  : Container(
                      color: const Color(0xFFF0EAE1),
                      child: const Icon(Icons.pets, color: darkBrown, size: 30),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.petName,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: espresso,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '${widget.breed} • ${widget.species}',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Age: ${widget.age.isNotEmpty ? widget.age : "N/A"} • Gender: ${widget.gender}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepIndicator() {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: _currentStep == 1 ? amber : Colors.grey.shade300,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                '1. Choose Option',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: _currentStep == 1 ? espresso : Colors.black54,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: _currentStep == 2 ? amber : Colors.grey.shade300,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                '2. Form Details',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: _currentStep == 2 ? espresso : Colors.black54,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStepOneOptions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Select Return / Rehoming Pathway',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: espresso,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Choose whether you wish to return the pet to their original donor/rescuer or request a new public rehoming listing.',
          style: TextStyle(fontSize: 13, color: Colors.black87),
        ),
        const SizedBox(height: 16),

        // Option A Card
        _buildOptionCard(
          id: 'return_to_donor',
          title: 'Option A: Return to Original Donor',
          subtitle:
              'Return the pet to the original verified donor/rescuer who placed the pet for adoption. The donor will receive your request and can accept or decline.',
          icon: Icons.assignment_return_outlined,
          badgeText: 'Direct Return',
        ),

        const SizedBox(height: 14),

        // Option B Card
        _buildOptionCard(
          id: 'public_rehoming',
          title: 'Option B: Request Public Rehoming',
          subtitle:
              'Find a new loving home for the pet. PetMatch administrators review the listing details and fresh photographs to publish a public rehoming profile.',
          icon: Icons.public_outlined,
          badgeText: 'New Public Listing',
        ),

        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: () {
              setState(() => _currentStep = 2);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: espresso,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Continue to Details',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                SizedBox(width: 8),
                Icon(Icons.arrow_forward_rounded, size: 18),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOptionCard({
    required String id,
    required String title,
    required String subtitle,
    required IconData icon,
    required String badgeText,
  }) {
    final isSelected = _selectedOption == id;

    return InkWell(
      onTap: () => setState(() => _selectedOption = id),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? warmAmber.withOpacity(0.08) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? warmAmber : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? warmAmber.withOpacity(0.12)
                  : Colors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isSelected ? warmAmber : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: isSelected ? Colors.white : darkBrown,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isSelected ? darkBrown : espresso,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? amber.withOpacity(0.2)
                              : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          badgeText,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? darkBrown : Colors.black54,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Radio<String>(
                  value: id,
                  groupValue: _selectedOption,
                  activeColor: warmAmber,
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedOption = val);
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade800,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepTwoForm() {
    final isOptionA = _selectedOption == 'return_to_donor';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Pathway indicator badge
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: warmAmber.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: warmAmber.withOpacity(0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isOptionA
                    ? Icons.assignment_return_outlined
                    : Icons.public_outlined,
                size: 16,
                color: darkBrown,
              ),
              const SizedBox(width: 6),
              Text(
                isOptionA
                    ? 'Pathway: Return to Original Donor'
                    : 'Pathway: Request Public Rehoming',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: darkBrown,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Dropdown for the 7 Required Reasons
        const Text(
          'Reason for Return / Rehoming *',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: espresso,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: _selectedReason,
              items: requiredReasons.map((reason) {
                return DropdownMenuItem<String>(
                  value: reason,
                  child: Text(
                    reason,
                    style: const TextStyle(fontSize: 14, color: darkBrown),
                  ),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedReason = val);
              },
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Short Description
        const Text(
          'Description *',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: espresso,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _descriptionController,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: 'Explain the reason and circumstances in detail...',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: warmAmber, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Optional Additional Info
        const Text(
          'Additional Information (Optional)',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: espresso,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _additionalInfoController,
          maxLines: 2,
          decoration: InputDecoration(
            hintText: 'Any extra details, medical items, microchip notes, or care items...',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: warmAmber, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Photos Section:
        // Option A: Optional updated photos
        // Option B: Mandatory fresh photographs
        _buildPhotosSection(isOptionA),

        // Option B specific: Full New Pet Listing Form
        if (!isOptionA) ...[
          const SizedBox(height: 20),
          _buildRehomingListingFormSection(),
        ],

        const SizedBox(height: 24),

        // Bottom Actions
        Row(
          children: [
            Expanded(
              flex: 1,
              child: OutlinedButton(
                onPressed: () => setState(() => _currentStep = 1),
                style: OutlinedButton.styleFrom(
                  foregroundColor: espresso,
                  side: const BorderSide(color: espresso),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Back'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: _submitRequest,
                style: ElevatedButton.styleFrom(
                  backgroundColor: espresso,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  isOptionA
                      ? 'Submit Return to Donor'
                      : 'Submit Public Rehoming',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPhotosSection(bool isOptionA) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: !isOptionA && _uploadedPhotoUrls.isEmpty
              ? Colors.redAccent.withOpacity(0.5)
              : Colors.grey.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.camera_alt_outlined,
                color: !isOptionA ? warmAmber : darkBrown,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isOptionA
                      ? 'Current Pet Photos (Optional)'
                      : 'Mandatory Fresh Current Photographs *',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: !isOptionA ? darkBrown : espresso,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isOptionA
                ? 'Attach recent photos showing the pet’s current condition (optional).'
                : 'Old listing photos cannot be reused. Please take a live camera photo or select a fresh photo showing the pet recently.',
            style: TextStyle(
              fontSize: 12,
              color: !isOptionA ? Colors.red.shade800 : Colors.black54,
              fontWeight: !isOptionA ? FontWeight.w500 : FontWeight.normal,
            ),
          ),
          const SizedBox(height: 12),

          // Action Buttons: Live Camera or Photo Picker
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isUploadingPhoto
                      ? null
                      : () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera, size: 18),
                  label: const Text('Live Camera'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: darkBrown,
                    side: const BorderSide(color: darkBrown),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isUploadingPhoto
                      ? null
                      : () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library, size: 18),
                  label: const Text('Fresh Picker'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: darkBrown,
                    side: const BorderSide(color: darkBrown),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),

          if (_isUploadingPhoto) ...[
            const SizedBox(height: 12),
            const Center(
              child: CupertinoActivityIndicator(radius: 12, color: darkBrown),
            ),
          ],

          if (_uploadedPhotoUrls.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(_uploadedPhotoUrls.length, (i) {
                return Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 75,
                        height: 75,
                        child: AppNetworkImage(
                          imageUrl: _uploadedPhotoUrls[i],
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: InkWell(
                        onTap: () => _removePhoto(i),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.redAccent,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRehomingListingFormSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.edit_note_rounded, color: darkBrown, size: 22),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'New Pet Listing Form (Reference Pre-filled)',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: espresso,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Information below is pre-filled from the previous record as reference. Update any fields to reflect the pet’s current profile.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 14),

          _buildFormField('Pet Name', _petNameController),
          _buildFormField('Animal Type / Category', _animalTypeController),
          _buildFormField('Breed', _breedController),
          _buildFormField('Age', _ageController),
          _buildFormField('Gender', _genderController),
          _buildFormField('Description / Bio', _rehomeDescController, maxLines: 3),
          _buildFormField('Health Info', _healthInfoController,
              hint: 'e.g. Spayed/Neutered, allergies, chronic conditions...'),
          _buildFormField('Vaccination Info', _vaccineInfoController,
              hint: 'e.g. Rabies, DHPP up to date, vaccination date...'),
          _buildFormField('Behavior & Temperament', _behaviorController,
              hint: 'e.g. Friendly with kids, house-trained, high energy...'),
          _buildFormField('Current Location', _locationController,
              hint: 'e.g. City, neighborhood...'),
          _buildFormField('Adoption Requirements', _requirementsController,
              hint: 'e.g. Fenced yard, indoor only, experienced owner...',
              maxLines: 2),
        ],
      ),
    );
  }

  Widget _buildFormField(
    String label,
    TextEditingController controller, {
    String? hint,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: espresso,
            ),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: controller,
            maxLines: maxLines,
            decoration: InputDecoration(
              hintText: hint,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              filled: true,
              fillColor: const Color(0xFFFDFBF7),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: warmAmber),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
