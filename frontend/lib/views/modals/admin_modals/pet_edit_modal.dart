import 'package:petadoption/helpers/api_error_helper.dart';
import 'package:petadoption/helpers/local_image.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/helpers/colors.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:petadoption/custom_widgets/adoption_fee_section.dart';
import 'package:petadoption/custom_widgets/pet_location_picker_field.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/viewModel/admin_view_models/pet_admin_view_model.dart';
import 'package:petadoption/viewModel/pet_view_model.dart';
import 'package:petadoption/views/widgets/ai_visual_matches_card.dart';
import 'package:petadoption/views/widgets/bird_coverage_info_banner.dart';
import 'package:provider/provider.dart';

class PetEditModal extends StatefulWidget {
  final PetResponse pet;

  const PetEditModal({
    super.key,
    required this.pet,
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
  bool? _isFree;
  double? _selectedLatitude;
  double? _selectedLongitude;
  String? _selectedLocationLabel;

  static String _normalizeAge(dynamic rawAge) {
    if (rawAge == null) return '';
    final text = rawAge.toString().trim();
    if (text.isEmpty) return '';
    final parsed = int.tryParse(text);
    if (parsed != null && parsed >= 0) {
      return parsed.toString();
    }
    final lower = text.toLowerCase();
    if (lower.contains('puppy') || lower.contains('kitten')) {
      return '0';
    }
    if (lower.contains('adult') ||
        lower.contains('young') ||
        lower.contains('senior')) {
      return '1';
    }
    return '1';
  }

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

    final initialAge = _normalizeAge(widget.pet.age ?? viewModel.pet?.age);
    if (initialAge.isNotEmpty) {
      final parsed = int.tryParse(initialAge);
      if (parsed != null) {
        widget.pet.age = parsed;
        viewModel.pet?.age = parsed;
      }
    }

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
    final isAnimalTypeDisabled = viewModel.isAnimalTypeDisabled;
    final isBreedDisabled = viewModel.isBreedDisabled;
    final helperText = viewModel.animalTypeHelperText;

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
                hintText: "Animal Type",
                labelText: "Animal Type",
                readOnly: true,
                enabled: viewModel.isEdit && !isAnimalTypeDisabled,
                autovalidateMode: AutovalidateMode.disabled,
                fillColor:
                    isAnimalTypeDisabled ? Colors.grey.shade100 : Colors.white,
                onTap: isAnimalTypeDisabled ? null : viewModel.getAnimalType,
                icon: isAnimalTypeDisabled
                    ? Icons.lock_outline
                    : Icons.animation_outlined,
                validator: (value) {
                  if (!viewModel.hasImage) return null;
                  if (value == null || value.isEmpty) {
                    return 'Enter Your Pets Type Please';
                  }
                  return null;
                },
              ),
              if (helperText != null) ...[
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Row(
                    children: [
                      Icon(
                        viewModel.hasImage && !viewModel.isApprovedOrLiveLocked
                            ? Icons.auto_awesome
                            : Icons.lock_outline,
                        size: 13,
                        color: viewModel.hasImage &&
                                !viewModel.isApprovedOrLiveLocked
                            ? Colors.amber.shade800
                            : Colors.brown.shade600,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          helperText,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: viewModel.hasImage &&
                                    !viewModel.isApprovedOrLiveLocked
                                ? FontWeight.w600
                                : FontWeight.normal,
                            color: viewModel.hasImage &&
                                    !viewModel.isApprovedOrLiveLocked
                                ? Colors.brown.shade700
                                : Colors.brown.shade600,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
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
            enabled: viewModel.isEdit && !isBreedDisabled,
            autovalidateMode: AutovalidateMode.disabled,
            fillColor: isBreedDisabled ? Colors.grey.shade100 : Colors.white,
            onTap: isBreedDisabled
                ? null
                : () async {
                    await viewModel.getBreeds();
                    if (!mounted) return;
                    if ((viewModel.pet?.breed ?? '').trim().isNotEmpty) {
                      _breedFieldKey.currentState?.reset();
                      breedController.text = viewModel.pet?.breed ?? '';
                    }
                  },
            icon: Icons.type_specimen,
            validator: (value) {
              if (!viewModel.hasImage) return null;
              if (value == null || value.isEmpty) {
                return 'Enter Your Pets Breed Please';
              }
              return null;
            },
          ),
          DefaultTextInput(
            controller: ageController,
            labelText: "Age",
            hintText: "Age",
            enabled: viewModel.isEdit,
            keyboardType: TextInputType.number,
            icon: Icons.line_weight_sharp,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Enter Your Pets Age Please';
              }
              return null;
            },
          ),
          DefaultTextInput(
            controller: genderController,
            labelText: "Gender",
            hintText: "Gender",
            enabled: viewModel.isEdit,
            readOnly: true,
            onTap: viewModel.getGender,
            icon: Icons.g_mobiledata,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Enter Your Pets Gender Please';
              }
              return null;
            },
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
          ],
        ],
      ),
    );
  }

  Widget _buildCharacterImage(PetAdminViewModel viewModel) {
    final matches = viewModel.topVisualMatches;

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
              color: viewModel.isEdit
                  ? (viewModel.path != null ? Colors.brown : darkbrown)
                  : Colors.grey,
              borderRadius: BorderRadius.circular(30),
              child: InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: (viewModel.isEdit &&
                        !viewModel.isSubmitting &&
                        !viewModel.isAnalyzingImage)
                    ? () async {
                        final errorMessage = await viewModel.savePetImagePath();
                        if (!mounted) return;
                        if (errorMessage == null) {
                          _resetSpeciesAndBreedValidation(viewModel);
                          return;
                        }
                        final title = errorMessage.contains('does not match')
                            ? 'Image does not match listing'
                            : 'Unclear pet photo';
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
                      ],
                      Text(
                        viewModel.isAnalyzingImage
                            ? "Checking image..."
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
            if (viewModel.path != null)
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
        if (viewModel.path != null && matches.isNotEmpty)
          AiVisualMatchesCard(
            matches: matches,
            selectedBreedName: viewModel.pet?.breed,
            onSelectMatch: viewModel.isEdit
                ? (match) async {
                    await viewModel.selectBreedFromMatch(match);
                    if (mounted) {
                      if ((viewModel.pet?.breed ?? '').trim().isNotEmpty) {
                        _breedFieldKey.currentState?.reset();
                      }
                      breedController.text = viewModel.pet?.breed ?? '';
                    }
                  }
                : null,
          ),
      ],
    );
  }

  Future<void> _handleUpdate(PetAdminViewModel viewModel) async {
    if (viewModel.isSubmitting) return;
    if (!(formKey.currentState?.validate() ?? false)) return;

    if (viewModel.isEdit) {
      final feeError =
          validateAdoptionFeeSelection(_isFree, _feeController.text);
      if (feeError != null) {
        await showSubmissionErrorDialog(
          context,
          feeError,
          title: 'Adoption fee required',
        );
        return;
      }
    }

    var ageText = ageController.text.trim();
    var parsedAge = int.tryParse(ageText);
    if (parsedAge == null) {
      final normalized = _normalizeAge(ageText);
      parsedAge = int.tryParse(normalized);
      if (parsedAge != null) {
        ageController.text = normalized;
      }
    }
    if (parsedAge == null || parsedAge < 0) {
      await showSubmissionErrorDialog(
        context,
        'Please enter a valid whole number for pet age (0 or greater).',
        title: 'Invalid age',
      );
      return;
    }

    final isFree = _isFree ?? widget.pet.isFreeAdoption;
    final parsedFee =
        isFree ? 0 : (int.tryParse(_feeController.text.trim()) ?? 0);

    final result = await viewModel.updatePet(
      nameController.text.trim(),
      parsedAge,
      descriptionController.text.trim(),
      rejectionReason.text.trim().isEmpty ? null : rejectionReason.text.trim(),
      latitude: _selectedLatitude,
      longitude: _selectedLongitude,
      locationLabel: _selectedLocationLabel,
      isFree: viewModel.isEdit ? isFree : null,
      adoptionFeePkr: viewModel.isEdit ? parsedFee : null,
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
