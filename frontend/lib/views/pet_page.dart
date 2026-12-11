import 'package:petadoption/helpers/api_error_helper.dart';
import 'package:petadoption/helpers/identity_verification_helper.dart';
import 'package:petadoption/helpers/local_image.dart';
import 'package:petadoption/services/global_service.dart';
import '../custom_widgets/pet_care_fields.dart';
import '../custom_widgets/adoption_fee_section.dart';
import '../custom_widgets/special_needs_section.dart';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:petadoption/helpers/locator.dart';
import '../custom_widgets/web_camera_capture.dart';
import 'package:provider/provider.dart';
import 'package:petadoption/viewModel/pet_view_model.dart';
import 'package:petadoption/custom_widgets/default_text_input.dart';
import 'package:petadoption/custom_widgets/pet_age_input_field.dart';
import 'package:petadoption/helpers/pet_age_formatter.dart';
import 'package:petadoption/custom_widgets/pet_location_picker_field.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/views/widgets/ai_visual_matches_card.dart';
import 'package:petadoption/views/widgets/bird_coverage_info_banner.dart';

class PetPage extends StatefulWidget {
  const PetPage({super.key});

  @override
  State<PetPage> createState() => _PetPageState();
}

class _PetPageState extends State<PetPage> {
  final GlobalKey<FormState> formKeypet = GlobalKey<FormState>();
  final GlobalKey<FormFieldState<String>> _animalTypeFieldKey =
      GlobalKey<FormFieldState<String>>();
  final GlobalKey<FormFieldState<String>> _breedFieldKey =
      GlobalKey<FormFieldState<String>>();
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();
  final NavigationService _navigationService = locator<NavigationService>();

  late TextEditingController nameController;

  late TextEditingController breedController;
  late TextEditingController ageController;
  late TextEditingController genderController;
  late TextEditingController descriptionController;
  late TextEditingController _feeController;
  late TextEditingController _specialNeedsDetailsController;
  bool? _isFree;
  bool _isSpecialNeeds = false;
  PetAgeUnit _selectedAgeUnit = PetAgeUnit.years;
  double? _selectedLatitude;
  double? _selectedLongitude;
  String? _selectedLocationLabel;
  bool _isApplyingDraft = false;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController();
    breedController = TextEditingController();
    ageController = TextEditingController();
    genderController = TextEditingController();
    descriptionController = TextEditingController();
    _feeController = TextEditingController();
    _specialNeedsDetailsController = TextEditingController();

    nameController.addListener(_onDraftTextChanged);
    ageController.addListener(_onDraftTextChanged);
    descriptionController.addListener(_onDraftTextChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PetViewModel>().checkUnifiedVerificationStatus();
        _restoreDraft();
      }
    });
  }

  void _onDraftTextChanged() {
    if (_isApplyingDraft || !mounted) return;
    context.read<PetViewModel>().updateDraftTextFields(
          name: nameController.text,
          age: ageController.text,
          description: descriptionController.text,
        );
  }

  Future<void> _restoreDraft() async {
    final viewModel = context.read<PetViewModel>();
    final restored = await viewModel.restoreDraftForCurrentUser();
    if (!mounted) return;

    _isApplyingDraft = true;
    nameController.text = viewModel.draftName;
    ageController.text = viewModel.draftAge;
    _selectedAgeUnit = PetAgeFormatter.inferUnit(viewModel.draftAge);
    descriptionController.text = viewModel.draftDescription;
    _isApplyingDraft = false;

    if (restored) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Unfinished draft restored'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 2),
          ),
        );
    }
  }

  Future<void> _handleDiscardDraft(PetViewModel viewModel) async {
    if (viewModel.isSubmitting) return;
    await viewModel.clearDraft();
    if (!mounted) return;
    _isApplyingDraft = true;
    nameController.clear();
    ageController.clear();
    descriptionController.clear();
    _feeController.clear();
    _specialNeedsDetailsController.clear();
    setState(() {
      _isFree = null;
      _isSpecialNeeds = false;
      _selectedAgeUnit = PetAgeUnit.years;
    });
    _isApplyingDraft = false;
    formKeypet.currentState?.reset();
    _resetSpeciesAndBreedValidation(viewModel);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Draft discarded'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
  }

  void _resetSpeciesAndBreedValidation(PetViewModel viewModel) {
    _animalTypeFieldKey.currentState?.reset();
    _breedFieldKey.currentState?.reset();
    viewModel.animaltypeController.text =
        viewModel.selectedAnimalTypeName ?? "";
    breedController.text = viewModel.selectedBreedName ?? "";
  }

  @override
  void dispose() {
    nameController.removeListener(_onDraftTextChanged);
    ageController.removeListener(_onDraftTextChanged);
    descriptionController.removeListener(_onDraftTextChanged);
    nameController.dispose();

    breedController.dispose();
    ageController.dispose();
    genderController.dispose();
    descriptionController.dispose();
    _feeController.dispose();
    _specialNeedsDetailsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    PetViewModel viewModel = context.watch<PetViewModel>();

    viewModel.animaltypeController.text =
        viewModel.selectedAnimalTypeName ?? "";
    breedController.text = viewModel.selectedBreedName ?? "";
    genderController.text = viewModel.gender;

    return Scaffold(
      key: scaffoldKey,
      appBar: AppBar(
        backgroundColor: const Color(0xFF5D1F00),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Add Pet',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed:
              viewModel.isSubmitting ? null : () => _navigationService.pop(),
        ),
        actions: [
          if (viewModel.hasDraftContent)
            TextButton.icon(
              onPressed: viewModel.isSubmitting
                  ? null
                  : () => _handleDiscardDraft(viewModel),
              icon: const Icon(Icons.delete_sweep_outlined, size: 18),
              label: const Text('Discard Draft'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
              ),
            ),
          IconButton(
            tooltip: 'Photo tips',
            onPressed: viewModel.isSubmitting ? null : () => viewModel.loadModel(),
            icon: const Icon(Icons.help_outline_rounded),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/bg.png', fit: BoxFit.cover),
          SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 28),
              child: Padding(
                padding: const EdgeInsets.all(10.0),
                child: Column(
                  children: [
                    _buildVerificationBanner(viewModel),
                    _buildCharacterImage(viewModel),
                    const SizedBox(height: 16),
                    Container(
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
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          _buildAddPetForm(viewModel),
                          Material(
                            type: MaterialType.transparency,
                            child: PetCareFields(
                                key: ValueKey('care_${viewModel.draftRevision}'),
                                value: viewModel.careProfile,
                                onChanged: viewModel.setCareProfile),
                          ),
                          const SizedBox(height: 10),
                          InkWell(
                            onTap: viewModel.isSubmitting
                                ? null
                                : () => _handleSubmit(viewModel),
                            child: _buildAddPetButton(viewModel.isSubmitting),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerificationBanner(PetViewModel viewModel) {
    if (viewModel.isVerificationVerified) {
      return const SizedBox.shrink();
    }

    final isPending = viewModel.isVerificationPending;
    final title = isPending
        ? IdentityVerificationHelper.petListingPendingTitle
        : IdentityVerificationHelper.petListingUnverifiedTitle;
    final message = isPending
        ? IdentityVerificationHelper.petListingPendingMessage
        : IdentityVerificationHelper.petListingUnverifiedMessage;

    return Container(
      key: const Key('pet_verification_banner'),
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isPending ? const Color(0xFFFFF8E1) : const Color(0xFFFBE9E7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPending ? Colors.amber.shade700 : Colors.deepOrange.shade400,
          width: 1.5,
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isPending ? Icons.pending_actions_rounded : Icons.shield_outlined,
                color: isPending ? Colors.amber.shade900 : Colors.deepOrange.shade900,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isPending ? Colors.amber.shade900 : Colors.deepOrange.shade900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: Colors.brown.shade900,
            ),
          ),
          if (!isPending) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                key: const Key('banner_complete_verification_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5D1F00),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                onPressed: () async {
                  await _navigationService.pushNamed(
                    Routes.userverification,
                    data: {
                      'userId': locator<GlobalService>().getuser()?.userId,
                      'user': locator<GlobalService>().getuser(),
                    },
                    args: TransitionType.slideBottom,
                  );
                  if (mounted) {
                    await context.read<PetViewModel>().checkUnifiedVerificationStatus();
                  }
                },
                icon: const Icon(Icons.verified_user_outlined, size: 18),
                label: const Text(
                  IdentityVerificationHelper.petListingUnverifiedAction,
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _handlePhotoUpload(PetViewModel viewModel) async {
    if (viewModel.isAnalyzingBreed || viewModel.isSubmitting) return;

    if (!viewModel.isVerificationVerified) {
      await IdentityVerificationHelper.showDonorPetVerificationDialog(
        context: context,
        status: viewModel.unifiedVerificationStatus,
        navigationService: _navigationService,
        userId: locator<GlobalService>().getuser()?.userId,
        userData: locator<GlobalService>().getuser(),
      );
      if (mounted) {
        await context.read<PetViewModel>().checkUnifiedVerificationStatus();
      }
      return;
    }

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Text(
                    'Upload Photo',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF5D1F00),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  key: const Key('take_photo_camera_option'),
                  leading: const Icon(Icons.camera_alt_outlined,
                      color: Color(0xFF5D1F00)),
                  title: const Text('Take Photo (Camera)'),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
                ),
                ListTile(
                  key: const Key('choose_from_gallery_option'),
                  leading: const Icon(Icons.photo_library_outlined,
                      color: Color(0xFF5D1F00)),
                  title: const Text('Choose from Gallery'),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (source == null || !mounted) return;

    XFile? photo;
    try {
      if (viewModel.pickImageOverride != null) {
        photo = await viewModel.pickImageOverride!(source);
      } else if (source == ImageSource.camera && kIsWeb) {
        photo = await showWebCameraCaptureDialog(context);
      } else {
        photo = await ImagePicker().pickImage(
          source: source,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 85,
        );
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              source == ImageSource.camera
                  ? 'Camera is not available on this device: ${e.message ?? e.code}'
                  : 'Unable to access gallery: ${e.message ?? e.code}',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              source == ImageSource.camera
                  ? 'Camera is not available or permission was denied.'
                  : 'Failed to pick photo: $e',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    if (photo == null || !mounted) return;

    final errorMessage = await viewModel.analyzePhotoAndApply(photo);
    if (!mounted) return;
    if (errorMessage == null) {
      _resetSpeciesAndBreedValidation(viewModel);
      return;
    }
    await showSubmissionErrorDialog(
      context,
      errorMessage,
      title: 'Unclear pet photo',
    );
  }

  Widget _buildCharacterImage(PetViewModel viewModel) {
    final hasImage = viewModel.selectedPhotoBytes != null ||
        (viewModel.path != null && viewModel.path!.trim().isNotEmpty);

    Widget photoContent;
    if (viewModel.selectedPhotoBytes != null) {
      photoContent = Image.memory(
        viewModel.selectedPhotoBytes!,
        key: ValueKey(viewModel.path ?? viewModel.draftRevision),
        width: 130,
        height: 130,
        fit: BoxFit.cover,
      );
    } else if (viewModel.path != null && viewModel.path!.trim().isNotEmpty) {
      photoContent = Image(
        key: ValueKey(viewModel.path),
        image: localImageProvider(viewModel.path!),
        width: 130,
        height: 130,
        fit: BoxFit.cover,
      );
    } else {
      photoContent = Container(
        color: const Color.fromARGB(255, 255, 247, 240),
        alignment: Alignment.center,
        child: Image.asset(
          'assets/images/signup.png',
          width: 90,
          height: 90,
          fit: BoxFit.contain,
        ),
      );
    }

    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            // Circular Pet Photo Avatar
            GestureDetector(
              key: const Key('pet_photo_preview_container'),
              onTap: (viewModel.isAnalyzingBreed || viewModel.isSubmitting)
                  ? null
                  : () => _handlePhotoUpload(viewModel),
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(
                    color: const Color(0xFF5D1F00).withValues(alpha: 0.2),
                    width: 3,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: photoContent,
                ),
              ),
            ),

            // Circular Camera Icon Badge on Bottom-Right
            Positioned(
              right: 2,
              bottom: 2,
              child: Material(
                key: const Key('upload_photo_button'),
                color: const Color(0xFF5D1F00),
                shape: const CircleBorder(),
                elevation: 4,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: (viewModel.isAnalyzingBreed || viewModel.isSubmitting)
                      ? null
                      : () => _handlePhotoUpload(viewModel),
                  child: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: viewModel.isAnalyzingBreed
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CupertinoActivityIndicator(
                              radius: 8,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.camera_alt_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                  ),
                ),
              ),
            ),

            // Remove/discard photo button if an image is selected
            if (hasImage)
              Positioned(
                top: 2,
                right: 2,
                child: Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  elevation: 3,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: viewModel.isSubmitting
                        ? null
                        : () {
                            viewModel.removeImage();
                            _resetSpeciesAndBreedValidation(viewModel);
                          },
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Colors.deepOrange.shade300, width: 1.5),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.deepOrange,
                        size: 16,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: (viewModel.isAnalyzingBreed || viewModel.isSubmitting)
              ? null
              : () => _handlePhotoUpload(viewModel),
          child: Text(
            hasImage ? "Tap to change photo" : "Choose photo & check breed",
            style: const TextStyle(
              color: Color(0xFF5D1F00),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (viewModel.hasPhoto && viewModel.topVisualMatches.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AiVisualMatchesCard(
              matches: viewModel.topVisualMatches,
              selectedBreedName: viewModel.selectedBreedName,
              fallbackBreedChipLabel: viewModel.fallbackBreedChipLabel,
              subtitleText: viewModel.visualMatchesSubtitle,
              onSelectMatch: viewModel.isSubmitting
                  ? null
                  : (match) async {
                      await viewModel.selectBreedFromMatch(match);
                      if (!mounted) return;
                      if ((viewModel.selectedBreedName ?? '')
                          .trim()
                          .isNotEmpty) {
                        _breedFieldKey.currentState?.reset();
                        breedController.text =
                            viewModel.selectedBreedName ?? '';
                      }
                    },
            ),
          )
        else ...[
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              "Upload a clear photo of one pet for AI breed suggestions (supports 37 cat/dog breeds & select birds; mixed ancestry may vary).",
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF6E5644),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAddPetForm(PetViewModel viewModel) {
    return Form(
      key: formKeypet,
      child: Column(
        spacing: 5,
        children: [
          const SizedBox(height: 15),
          DefaultTextInput(
            controller: nameController,
            hintText: "Name",
            icon: Icons.pets,
            borderRadius: BorderRadius.circular(30),
            validator: (value) => value == null || value.isEmpty
                ? 'Enter Your Animal Name Please'
                : null,
          ),
          DefaultTextInput(
            fieldKey: _animalTypeFieldKey,
            controller: viewModel.animaltypeController,
            hintText: "Animal Type",
            icon: viewModel.hasPhoto ? Icons.lock_outline : Icons.animation,
            readOnly: true,
            enabled: false,
            borderRadius: BorderRadius.circular(30),
            autovalidateMode: AutovalidateMode.disabled,
            fillColor: Colors.grey.shade200,
            onTap: null,
            validator: (value) {
              if (!viewModel.hasPhoto) return null;
              return value == null || value.isEmpty
                  ? 'Enter Animal Type Please'
                  : null;
            },
          ),
          if (viewModel.animalTypeHelperText != null)
            Padding(
              padding: const EdgeInsets.only(left: 12, bottom: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (viewModel.hasPhoto) ...[
                      Icon(
                        Icons.auto_awesome,
                        size: 14,
                        color: Colors.amber.shade800,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        viewModel.animalTypeHelperText!,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: viewModel.hasPhoto
                              ? FontWeight.w600
                              : FontWeight.normal,
                          color: viewModel.hasPhoto
                              ? Colors.brown.shade700
                              : Colors.grey.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (viewModel.shouldShowBirdCoverageNote)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: BirdCoverageInfoBanner(
                message: PetViewModel.birdLimitedCoverageMessage,
              ),
            ),
          Row(
            children: [
              Expanded(
                child: DefaultTextInput(
                  fieldKey: _breedFieldKey,
                  controller: breedController,
                  hintText: "Breed Type",
                  icon: Icons.type_specimen,
                  readOnly: true,
                  enabled: !viewModel.isBreedLocked,
                  borderRadius: BorderRadius.circular(30),
                  autovalidateMode: AutovalidateMode.disabled,
                  fillColor: viewModel.isBreedLocked
                      ? Colors.grey.shade200
                      : Colors.white,
                  onTap: viewModel.isBreedLocked
                      ? null
                      : () async {
                          await viewModel
                              .getAnimalBreed(viewModel.selectedAnimalTypeId);
                          if (!mounted) return;
                          if ((viewModel.selectedBreedName ?? '')
                              .trim()
                              .isNotEmpty) {
                            _breedFieldKey.currentState?.reset();
                            breedController.text =
                                viewModel.selectedBreedName ?? '';
                          }
                        },
                  validator: (value) {
                    if (!viewModel.hasPhoto) return null;
                    return value == null || value.isEmpty
                        ? 'Enter Animal Breed Please'
                        : null;
                  },
                ),
              ),
              const SizedBox(width: 5),
              _addIconButton(
                viewModel.isBreedLocked
                    ? null
                    : () async {
                        await viewModel.addanimalBreed();
                        if (!mounted) return;
                        if ((viewModel.selectedBreedName ?? '')
                            .trim()
                            .isNotEmpty) {
                          _breedFieldKey.currentState?.reset();
                          breedController.text =
                              viewModel.selectedBreedName ?? '';
                        }
                      },
              ),
            ],
          ),
          PetAgeInputField(
            controller: ageController,
            selectedUnit: _selectedAgeUnit,
            onUnitChanged: (unit) {
              setState(() => _selectedAgeUnit = unit);
            },
            enabled: !viewModel.isSubmitting,
            borderRadius: BorderRadius.circular(30),
          ),
          DefaultTextInput(
            controller: genderController,
            hintText: "Gender",
            icon: Icons.g_mobiledata,
            readOnly: true,
            borderRadius: BorderRadius.circular(30),
            onTap: () => viewModel.getGender(),
            validator: (value) => value == null || value.isEmpty
                ? 'Enter Animal Gender Please'
                : null,
          ),
          DefaultTextInput(
            controller: descriptionController,
            hintText: "Description",
            borderRadius: BorderRadius.circular(30),
            icon: Icons.description,
          ),
          const SizedBox(height: 8),
          AdoptionFeeSection(
            isFree: _isFree,
            enabled: !viewModel.isSubmitting,
            isVerifiedNgo: _isVerifiedNgo(viewModel),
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
        ],
      ),
    );
  }

  bool _isVerifiedNgo(PetViewModel viewModel) {
    final user = locator<GlobalService>().getuser();
    if (user?.isNgo != true) return false;
    final vStatus = (user?.verificationStatus ?? '').trim().toLowerCase();
    return ['verified', 'approved', 'valid', 'done'].contains(vStatus) ||
        viewModel.isVerificationVerified;
  }

  Future<void> _handleSubmit(PetViewModel viewModel) async {
    if (viewModel.isSubmitting) return;
    if (!viewModel.isVerificationVerified) {
      await IdentityVerificationHelper.showDonorPetVerificationDialog(
        context: context,
        status: viewModel.unifiedVerificationStatus,
        navigationService: _navigationService,
        userId: locator<GlobalService>().getuser()?.userId,
        userData: locator<GlobalService>().getuser(),
      );
      if (mounted) {
        await context.read<PetViewModel>().checkUnifiedVerificationStatus();
      }
      return;
    }
    if (!viewModel.hasPhoto) {
      await showSubmissionErrorDialog(
        context,
        '${PetViewModel.uploadPhotoHelperText}.',
      );
      return;
    }
    if (!(formKeypet.currentState?.validate() ?? false)) return;

    final isVerifiedNgo = _isVerifiedNgo(viewModel);
    final feeError = validateAdoptionFeeSelection(
      _isFree,
      _feeController.text,
      isVerifiedNgo: isVerifiedNgo,
    );
    if (feeError != null) {
      await showSubmissionErrorDialog(context, feeError);
      return;
    }

    final parsedAge = PetAgeFormatter.parse(
      ageController.text.trim(),
      defaultUnit: _selectedAgeUnit,
    );
    if (parsedAge == null) {
      await showSubmissionErrorDialog(
        context,
        PetAgeFormatter.validationErrorMessage,
      );
      return;
    }

    final isFree = isVerifiedNgo ? (_isFree == true) : true;
    final parsedFee =
        isFree ? 0 : (int.tryParse(_feeController.text.trim()) ?? 0);

    final result = await viewModel.addPet(
      nameController.text.trim(),
      parsedAge.decimalYears,
      descriptionController.text.trim(),
      ageDisplay: parsedAge.display,
      latitude: _selectedLatitude,
      longitude: _selectedLongitude,
      locationLabel: _selectedLocationLabel,
      isFree: isFree,
      adoptionFeePkr: parsedFee,
      isSpecialNeeds: _isSpecialNeeds,
      specialNeedsDetails: _isSpecialNeeds
          ? _specialNeedsDetailsController.text.trim()
          : null,
    );

    if (!mounted) return;
    if (result.success) {
      showSubmissionSuccessSnackBar(context, result.message);
      Navigator.of(context).pop(true);
    } else {
      await showSubmissionErrorDialog(context, result.message);
    }
  }

  Widget _buildAddPetButton(bool isSubmitting) {
    return Opacity(
      opacity: isSubmitting ? 0.75 : 1.0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(50),
          color: isSubmitting
              ? Colors.grey.shade600
              : const Color.fromARGB(255, 163, 49, 14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSubmitting) ...[
              const SizedBox(
                width: 18,
                height: 18,
                child: CupertinoActivityIndicator(
                  radius: 8,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                "Adding pet...",
                style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
              ),
            ] else
              const Text(
                "Add pet",
                style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
              ),
          ],
        ),
      ),
    );
  }

  Widget _addIconButton(VoidCallback? onTap) {
    final isDisabled = onTap == null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDisabled ? Colors.grey.shade400 : Colors.brown,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(
          Icons.add,
          color: Colors.white,
          size: 20,
        ),
      ),
    );
  }
}
