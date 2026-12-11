import 'package:petadoption/helpers/api_error_helper.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/helpers/local_image.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/helpers/colors.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:petadoption/custom_widgets/pet_age_input_field.dart';
import 'package:petadoption/helpers/pet_age_formatter.dart';
import 'package:petadoption/custom_widgets/adoption_fee_section.dart';
import 'package:petadoption/custom_widgets/special_needs_section.dart';
import 'package:petadoption/custom_widgets/pet_care_fields.dart';
import 'package:petadoption/custom_widgets/pet_location_picker_field.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/viewModel/admin_view_models/pet_admin_view_model.dart';
import 'package:petadoption/viewModel/pet_view_model.dart';
import 'package:petadoption/views/widgets/ai_visual_matches_card.dart';
import 'package:petadoption/views/widgets/bird_coverage_info_banner.dart';
import 'package:provider/provider.dart';

class PetEditModal extends StatefulWidget {
  final PetResponse pet;
  final bool expandCareProfile;

  const PetEditModal({
    super.key,
    required this.pet,
    this.expandCareProfile = false,
  });

  @override
  State<PetEditModal> createState() => _PetEditModalState();
}

class _PetEditModalState extends State<PetEditModal> {
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();
  final GlobalKey<FormFieldState<String>> _animalTypeFieldKey =
      GlobalKey<FormFieldState<String>>();
  final GlobalKey<FormFieldState<String>> _breedFieldKey =
      GlobalKey<FormFieldState<String>>();

  late TextEditingController nameController;
  late TextEditingController ageController;
  late TextEditingController breedController;
  late TextEditingController genderController;
  late TextEditingController descriptionController;
  late TextEditingController animalTypeController;
  late TextEditingController rejectionReason;
  late TextEditingController _feeController;
  late TextEditingController _specialNeedsDetailsController;
  bool? _isFree;
  bool _isSpecialNeeds = false;
  PetAgeUnit _selectedAgeUnit = PetAgeUnit.years;
  double? _selectedLatitude;
  double? _selectedLongitude;
  String? _selectedLocationLabel;
  late Map<String, dynamic> _careProfile;

  @override
  void initState() {
    super.initState();

    final viewModel = context.read<PetAdminViewModel>();

    // Set initial data to ViewModel
    viewModel.isApproved = widget.pet.isApproved ?? "Pending";
    viewModel.setPet(widget.pet);

    _selectedLatitude = widget.pet.latitude;
    _selectedLongitude = widget.pet.longitude;
    _selectedLocationLabel = widget.pet.locationLabel ?? widget.pet.location;
    _careProfile = PetCareFields.normalizeCareProfile(widget.pet.careProfile);

    final initialAge = PetAgeFormatter.initialInputText(
      widget.pet.age ?? viewModel.pet?.age,
      ageDisplay: widget.pet.ageDisplay ?? viewModel.pet?.ageDisplay,
    );
    _selectedAgeUnit = PetAgeFormatter.inferUnit(
      widget.pet.age ?? viewModel.pet?.age,
      ageDisplay: widget.pet.ageDisplay ?? viewModel.pet?.ageDisplay,
    );

    // Initialize controllers with pet data or ViewModel data
    nameController = TextEditingController(text: widget.pet.name ?? '');
    ageController = TextEditingController(text: initialAge);
    breedController = TextEditingController(text: viewModel.pet?.breed ?? '');
    animalTypeController =
        TextEditingController(text: viewModel.pet?.animal ?? '');
    genderController = TextEditingController(text: widget.pet.gender ?? '');
    descriptionController =
        TextEditingController(text: widget.pet.description ?? '');
    rejectionReason =
        TextEditingController(text: widget.pet.rejectionReason ?? '');
    _isFree = widget.pet.isFreeAdoption;
    _feeController = TextEditingController(
      text: !widget.pet.isFreeAdoption && widget.pet.adoptionFeePkr > 0
          ? widget.pet.adoptionFeePkr.toString()
          : '',
    );
    _isSpecialNeeds = widget.pet.isSpecialNeeds;
    _specialNeedsDetailsController = TextEditingController(
      text: widget.pet.specialNeedsDetails ?? '',
    );
  }

  void _resetSpeciesAndBreedValidation(PetAdminViewModel viewModel) {
    _animalTypeFieldKey.currentState?.reset();
    _breedFieldKey.currentState?.reset();
    animalTypeController.text = viewModel.pet?.animal ?? '';
    breedController.text = viewModel.pet?.breed ?? '';
  }

  @override
  void dispose() {
    nameController.dispose();
    ageController.dispose();
    breedController.dispose();
    genderController.dispose();
    descriptionController.dispose();
    animalTypeController.dispose();
    rejectionReason.dispose();
    _feeController.dispose();
    _specialNeedsDetailsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    PetAdminViewModel viewModel = context.watch<PetAdminViewModel>();
    if (!viewModel.canEditPet(widget.pet)) {
      return Scaffold(
          appBar: AppBar(title: const Text('Pet details')),
          body: const Center(
              child: Text(
                  'This listing is read-only. Open it from available pets to view its details.')));
    }

    final vmPet = viewModel.pet;
    if (vmPet != null) {
      if (animalTypeController.text != (vmPet.animal ?? '')) {
        animalTypeController.text = vmPet.animal ?? '';
      }
      if (breedController.text != (vmPet.breed ?? '')) {
        breedController.text = vmPet.breed ?? '';
      }
      if (genderController.text != (vmPet.gender ?? '')) {
        genderController.text = vmPet.gender ?? '';
      }
    }

    return Scaffold(
      key: scaffoldKey,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/bg.png',
            fit: BoxFit.cover,
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color.fromARGB(255, 255, 247, 240),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              width: 3,
                              color: viewModel.isEdit ? darkbrown : Colors.grey,
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.start,
                                children: [
                                  GestureDetector(
                                    onTap: viewModel.setEdit,
                                    child: Icon(
                                      Icons.edit_document,
                                      size: 30,
                                      color: viewModel.isEdit
                                          ? darkbrown
                                          : Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                              _buildCharacterImage(viewModel),
                              _buildUpdatePet(viewModel),
                            ],
                          ),
                        ),
                        viewModel.isAdmin()
                            ? _buildAdminEdit(viewModel)
                            : SizedBox(),
                        const SizedBox(height: 10),
                        const SizedBox(height: 20),
                        InkWell(
                          onTap: (viewModel.isSubmitting ||
                                  viewModel.isAnalyzingImage)
                              ? null
                              : () => _handleUpdate(viewModel),
                          child: _buildUpdateStatusButton(viewModel),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpdatePet(PetAdminViewModel viewModel) {
    return Form(
      key: formKey,
      child: Column(
        spacing: 10,
        children: [
          const SizedBox(height: 15),
          DefaultTextInput(
            controller: nameController,
            labelText: "Name",
            hintText: "Name",
            enabled: viewModel.isEdit,
            icon: Icons.pets_outlined,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Enter Your Name Please';
              }
              return null;
            },
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DefaultTextInput(
                fieldKey: _animalTypeFieldKey,
                controller: animalTypeController,
                hintText: "Species",
                labelText: "Species",
                readOnly: true,
                enabled: false,
                autovalidateMode: AutovalidateMode.disabled,
                fillColor: Colors.grey.shade100,
                onTap: null,
                icon: Icons.lock_outline,
                validator: (value) {
                  if (!viewModel.hasImage) return null;
                  if (value == null || value.isEmpty) {
                    return 'Enter Your Pets Type Please';
                  }
                  return null;
                },
              ),
              if (viewModel.shouldShowBirdCoverageNote) ...[
                const SizedBox(height: 6),
                const BirdCoverageInfoBanner(
                  message: PetViewModel.birdLimitedCoverageMessage,
                ),
              ],
            ],
          ),
          DefaultTextInput(
            fieldKey: _breedFieldKey,
            controller: breedController,
            readOnly: true,
            hintText: "Breed",
            labelText: "Breed",
            enabled: false,
            autovalidateMode: AutovalidateMode.disabled,
            fillColor: Colors.grey.shade100,
            onTap: null,
            icon: Icons.lock_outline,
            validator: (value) {
              if (!viewModel.hasImage) return null;
              if (value == null || value.isEmpty) {
                return 'Enter Your Pets Breed Please';
              }
              return null;
            },
          ),
          PetAgeInputField(
            controller: ageController,
            labelText: "Age",
            selectedUnit: _selectedAgeUnit,
            onUnitChanged: (unit) {
              setState(() => _selectedAgeUnit = unit);
            },
            enabled: viewModel.isEdit,
          ),
          DefaultTextInput(
            controller: genderController,
            labelText: "Gender",
            hintText: "Gender",
            enabled: false,
            readOnly: true,
            fillColor: Colors.grey.shade100,
            onTap: null,
            icon: Icons.lock_outline,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Enter Your Pets Gender Please';
              }
              return null;
            },
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF6F0),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFFE67E00).withValues(alpha: 0.35),
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 15,
                  color: Color(0xFF3D1B00),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    PetAdminViewModel.lockedIdentityCaption,
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF3D1B00),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          DefaultTextInput(
            controller: descriptionController,
            hintText: "Description",
            labelText: "Description",
            enabled: viewModel.isEdit,
            icon: Icons.description,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Enter Your Pets Description Please';
              }
              return null;
            },
          ),
          DefaultTextInput(
            enabled: viewModel.isEdit,
            hintText: "Health Information",
            labelText: "Health Information",
            onTap: () => viewModel.gotoEdithealth(widget.pet),
            readOnly: true,
            icon: Icons.navigate_next_rounded,
          ),
          if (viewModel.isEdit) ...[
            const SizedBox(height: 8),
            AdoptionFeeSection(
              isFree: _isFree,
              enabled: !viewModel.isSubmitting,
              isVerifiedNgo: _isVerifiedNgo(),
              feeController: _feeController,
              onModeChanged: (free) {
                setState(() {
                  _isFree = free;
                  if (free) {
                    _feeController.clear();
                  }
                });
              },
            ),
            const SizedBox(height: 8),
            SpecialNeedsSection(
              isSpecialNeeds: _isSpecialNeeds,
              enabled: !viewModel.isSubmitting,
              detailsController: _specialNeedsDetailsController,
              onToggleChanged: (value) {
                setState(() => _isSpecialNeeds = value);
              },
            ),
            const SizedBox(height: 8),
            PetLocationPickerField(
              initialLatitude: _selectedLatitude,
              initialLongitude: _selectedLongitude,
              initialLabel: _selectedLocationLabel,
              onLocationChanged: (lat, lng, label) {
                _selectedLatitude = lat;
                _selectedLongitude = lng;
                _selectedLocationLabel = label;
              },
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF6F0),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFFE67E00).withValues(alpha: 0.35),
                ),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: PetCareFields(
                  title: 'Care & Lifestyle Profile',
                  helperSubtitle:
                      'Helps PetMatch AI match your pet with the right adopter lifestyle',
                  initiallyExpanded: widget.expandCareProfile,
                  value: _careProfile,
                  onChanged: (updated) {
                    setState(() => _careProfile = updated);
                  },
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCharacterImage(PetAdminViewModel viewModel) {
    final matches = viewModel.topVisualMatches;
    final isPhotoLocked = viewModel.isPhotoLockedByApplications;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(0, 5, 0, 5),
          decoration: BoxDecoration(
            color: viewModel.isEdit ? Colors.white : Colors.grey,
            border: Border.all(
              color: const Color.fromARGB(255, 255, 247, 240),
              width: 2,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: viewModel.selectedPhotoBytes != null
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    viewModel.selectedPhotoBytes!,
                    height: 130,
                    width: 130,
                    fit: BoxFit.cover,
                  ),
                )
              : viewModel.path != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image(
                        image: localImageProvider(viewModel.path!),
                        height: 130,
                        width: 130,
                        fit: BoxFit.cover,
                      ),
                    )
                  : (widget.pet.image != null && widget.pet.image!.isNotEmpty)
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: AppNetworkImage(
                            imageUrl: widget.pet.image!,
                            height: 130,
                            width: 130,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => const SizedBox(
                              height: 130,
                              width: 130,
                              child: Center(
                                child: CupertinoActivityIndicator(
                                  radius: 16,
                                  color: Color(0xFF3E2723),
                                ),
                              ),
                            ),
                            errorWidget: (context, url, error) => Image.asset(
                              'assets/images/signup.png',
                              height: 120,
                              fit: BoxFit.contain,
                            ),
                          ),
                        )
                      : Image.asset(
                          'assets/images/signup.png',
                          height: 120,
                          fit: BoxFit.contain,
                        ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Material(
              color: (viewModel.isEdit && !isPhotoLocked)
                  ? (viewModel.path != null ? Colors.brown : darkbrown)
                  : Colors.grey.shade400,
              borderRadius: BorderRadius.circular(30),
              child: InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: (viewModel.isEdit &&
                        !isPhotoLocked &&
                        !viewModel.isSubmitting &&
                        !viewModel.isAnalyzingImage)
                    ? () async {
                        final errorMessage = await viewModel.savePetImagePath();
                        if (!mounted) return;
                        if (errorMessage == null) {
                          _resetSpeciesAndBreedValidation(viewModel);
                          return;
                        }
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(errorMessage),
                            backgroundColor: const Color(0xFF3D1B00),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                        final title = errorMessage.startsWith('Photo rejected:')
                            ? 'Photo Rejected'
                            : (errorMessage.contains('does not match')
                                ? 'Image does not match listing'
                                : 'Unclear pet photo');
                        await showSubmissionErrorDialog(
                          context,
                          errorMessage,
                          title: title,
                        );
                      }
                    : null,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (viewModel.isAnalyzingImage) ...[
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CupertinoActivityIndicator(
                            radius: 8,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ] else if (isPhotoLocked) ...[
                        const Icon(
                          Icons.lock_outline,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        viewModel.isAnalyzingImage
                            ? "Checking image..."
                            : isPhotoLocked
                                ? "Photo Locked"
                                : ((viewModel.path != null ||
                                        widget.pet.image != null)
                                    ? "Change Image"
                                    : "Add Image"),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (viewModel.path != null && !isPhotoLocked)
              IconButton(
                tooltip: 'Remove image',
                onPressed: (viewModel.isEdit && !viewModel.isAnalyzingImage)
                    ? () {
                        viewModel.removeImagePath();
                        _resetSpeciesAndBreedValidation(viewModel);
                      }
                    : null,
                icon: Icon(
                  Icons.delete,
                  color: viewModel.isEdit ? darkbrown : Colors.grey,
                ),
              )
          ],
        ),
        if (isPhotoLocked) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF6F0),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFFE67E00).withValues(alpha: 0.45),
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 14,
                  color: Color(0xFFE67E00),
                ),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    PetAdminViewModel.photoLockedByApplicationsMessage,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF3D1B00),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (viewModel.path != null && matches.isNotEmpty)
          AiVisualMatchesCard(
            matches: matches,
            selectedBreedName: viewModel.pet?.breed,
            onSelectMatch: null,
          ),
      ],
    );
  }

  bool _isVerifiedNgo() {
    final user = locator<GlobalService>().getuser();
    if (user?.isAdmin == true && widget.pet.isShelterListing == true) {
      return true;
    }
    if (user?.isNgo != true) return false;
    final vStatus = (user?.verificationStatus ?? '').trim().toLowerCase();
    return ['verified', 'approved', 'valid', 'done'].contains(vStatus) ||
        widget.pet.shelterVerified == true;
  }

  Future<void> _handleUpdate(PetAdminViewModel viewModel) async {
    if (viewModel.isSubmitting) return;
    if (!(formKey.currentState?.validate() ?? false)) return;

    final isVerifiedNgo = _isVerifiedNgo();
    if (viewModel.isEdit) {
      final feeError = validateAdoptionFeeSelection(
        _isFree,
        _feeController.text,
        isVerifiedNgo: isVerifiedNgo,
      );
      if (feeError != null) {
        await showSubmissionErrorDialog(
          context,
          feeError,
          title: 'Adoption fee required',
        );
        return;
      }
    }

    final parsedAge = PetAgeFormatter.parse(
      ageController.text.trim(),
      defaultUnit: _selectedAgeUnit,
    );
    if (parsedAge == null) {
      await showSubmissionErrorDialog(
        context,
        PetAgeFormatter.validationErrorMessage,
        title: 'Invalid age',
      );
      return;
    }

    final isFree =
        isVerifiedNgo ? (_isFree ?? widget.pet.isFreeAdoption) : true;
    final parsedFee =
        isFree ? 0 : (int.tryParse(_feeController.text.trim()) ?? 0);

    final result = await viewModel.updatePet(
      nameController.text.trim(),
      parsedAge.decimalYears,
      descriptionController.text.trim(),
      rejectionReason.text.trim().isEmpty ? null : rejectionReason.text.trim(),
      ageDisplay: parsedAge.display,
      latitude: _selectedLatitude,
      longitude: _selectedLongitude,
      locationLabel: _selectedLocationLabel,
      isFree: viewModel.isEdit ? isFree : null,
      adoptionFeePkr: viewModel.isEdit ? parsedFee : null,
      careProfile: viewModel.isEdit ? _careProfile : null,
      isSpecialNeeds: viewModel.isEdit ? _isSpecialNeeds : null,
      specialNeedsDetails: viewModel.isEdit
          ? (_isSpecialNeeds ? _specialNeedsDetailsController.text.trim() : '')
          : null,
    );

    if (!mounted) return;
    if (result.success) {
      showSubmissionSuccessSnackBar(context, result.message);
      Navigator.of(context).pop(true);
    } else {
      await showSubmissionErrorDialog(
        context,
        result.message,
        title: 'Could not update pet',
      );
    }
  }

  Widget _buildUpdateStatusButton(PetAdminViewModel viewModel) {
    final isSubmitting = viewModel.isSubmitting;
    final label = viewModel.isAdmin()
        ? (isSubmitting ? 'Saving changes...' : 'Save approval & visibility')
        : (isSubmitting ? 'Saving details...' : 'Save pet details');

    return Opacity(
      opacity: isSubmitting ? 0.75 : 1.0,
      child: Container(
        padding: const EdgeInsets.fromLTRB(44, 12, 44, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(50),
          color: isSubmitting ? Colors.grey.shade600 : darkbrown,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSubmitting) ...[
              const SizedBox(
                width: 18,
                height: 18,
                child: CupertinoActivityIndicator(
                  radius: 9,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
            ],
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdminEdit(PetAdminViewModel viewModel) {
    String displayText = viewModel.pet?.isLive == true ? "Published" : "Hidden";
    Color liveColor = viewModel.pet?.isLive == true ? Colors.green : Colors.red;

    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withValues(alpha: 0.2),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Admin Section Title
            Text(
              "Admin Section",
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.blueGrey.shade700,
              ),
            ),
            const SizedBox(height: 20),

            const Text(
                'Approving a pending pet publishes it. Only approved, published pets appear to adopters. Tap Published to hide a listing.'),
            const SizedBox(height: 12),
            // Buttons Row
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: viewModel.isLive,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: liveColor.withValues(alpha: 0.1),
                        border: Border.all(color: liveColor),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          displayText,
                          style: TextStyle(
                            color: liveColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: viewModel.getisApproved,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: viewModel.getColor(),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Center(
                        child: Text(
                          viewModel.isApproved,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // More Info Button
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  viewModel.userInfo(widget.pet.donorId ?? "");
                },
                child: Text(
                  "User  Information",
                  style: TextStyle(
                    color: Colors.blue,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Rejection Reason Input
            DefaultTextInput(
              controller: rejectionReason,
              hintText: "Enter reason for rejection",
              labelText: "Rejection Reason",
              icon: Icons.cancel_outlined,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter rejection reason';
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }
}
