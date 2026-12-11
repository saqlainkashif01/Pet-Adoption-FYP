import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:petadoption/custom_widgets/delete_pet_dialog.dart';
import 'package:petadoption/custom_widgets/mode_switch_prompt.dart';
import '../../custom_widgets/adoption_fee_section.dart';
import '../../custom_widgets/special_needs_section.dart';
import '../../custom_widgets/breed_recognition_panel.dart';
import '../../custom_widgets/pet_care_summary.dart';
import '../../custom_widgets/pet_location_map_card.dart';
import '../../custom_widgets/xai_compatibility_card.dart';
import '../../custom_widgets/zoomable_pet_image_viewer.dart';
import '../../custom_widgets/download_pet_image_button.dart';
import '../../helpers/current_location.dart';
import '../../helpers/locator.dart';
import '../../services/global_service.dart';
import '../../services/navigation_service.dart';
import 'admin_modals/pet_edit_modal.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/helpers/pet_age_formatter.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:provider/provider.dart';
import '../../custom_widgets/appwidget.dart';
import '../../custom_widgets/stateful_wrapper.dart';
import '../../viewModel/detail_view_model.dart';

class DetailModal extends StatelessWidget {
  final PetResponse pet;
  DetailModal({super.key, required this.pet});
  final scaffoldKey = GlobalKey<ScaffoldState>();

  static List<String> _extractPetImages(PetResponse pet) {
    final List<String> list = [];
    void addClean(dynamic val) {
      if (val == null) return;
      if (val is List) {
        for (final item in val) {
          addClean(item);
        }
        return;
      }
      final str = val.toString().trim();
      if (str.isEmpty) return;
      if (str.startsWith('[') && str.endsWith(']')) {
        try {
          final decoded = jsonDecode(str);
          if (decoded is List) {
            for (final item in decoded) {
              addClean(item);
            }
            return;
          }
        } catch (_) {}
      }
      if (str.contains(',')) {
        for (final part in str.split(',')) {
          addClean(part);
        }
        return;
      }
      if (!list.contains(str)) {
        list.add(str);
      }
    }

    addClean(pet.image);
    addClean(pet.careProfile['photos']);
    addClean(pet.careProfile['images']);
    addClean(pet.careProfile['additional_images']);
    addClean(pet.recognition['photo_url']);

    return list;
  }

  @override
  Widget build(BuildContext context) {
    DetailViewModel viewModel = context.watch<DetailViewModel>();
    final targetPetId = (pet.petId ?? '').trim();
    final isCurrentPet = viewModel.isForPet(pet);
    final activePet = isCurrentPet ? (viewModel.pet ?? pet) : pet;
    final showLoading = !isCurrentPet ||
        (viewModel.isLoading &&
            targetPetId.isNotEmpty &&
            viewModel.loadedDetailPetId != targetPetId);

    return StatefulWrapper(
      onInit: () async => await viewModel.getData(pet),
      onDispose: () => viewModel.resetIfMatches(pet.petId),
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: const Color(0xFFFFF5EB),
        extendBody: true,
        body: showLoading
            ? const Center(
                child: CupertinoActivityIndicator(
                  radius: 16,
                  color: Color(0xFF522501),
                ),
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  final screenHeight = constraints.maxHeight;
                  final screenWidth = constraints.maxWidth;

                  return SingleChildScrollView(
                    child: SizedBox(
                      height: screenHeight,
                      child: Stack(
                        children: [
                          Builder(builder: (context) {
                            final petImages = _extractPetImages(activePet);
                            final hasImage = petImages.isNotEmpty ||
                                (activePet.image != null &&
                                    activePet.image!.trim().isNotEmpty);
                            final imagesList = petImages.isNotEmpty
                                ? petImages
                                : (activePet.image != null &&
                                        activePet.image!.trim().isNotEmpty
                                    ? [activePet.image!.trim()]
                                    : <String>[]);

                            return GestureDetector(
                              onTap: hasImage
                                  ? () {
                                      ZoomablePetImageViewer.show(
                                        context,
                                        imageUrls: imagesList,
                                        petName: activePet.name,
                                      );
                                    }
                                  : null,
                              child: MouseRegion(
                                cursor: hasImage
                                    ? SystemMouseCursors.click
                                    : SystemMouseCursors.basic,
                                child: Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.only(
                                        topLeft:
                                            Radius.circular(screenWidth * 0.04),
                                        topRight:
                                            Radius.circular(screenWidth * 0.04),
                                      ),
                                      child: AppNetworkImage(
                                        imageUrl: activePet.image ?? '',
                                        height: screenHeight * 0.35,
                                        width: screenWidth,
                                        fit: BoxFit.cover,
                                        placeholder: (context, url) =>
                                            const Center(
                                          child: CupertinoActivityIndicator(
                                            radius: 14,
                                            color: Color(0xFF522501),
                                          ),
                                        ),
                                        errorWidget: (context, url, error) =>
                                            AppWidget.imageLoad(),
                                      ),
                                    ),
                                    if (hasImage)
                                      Positioned(
                                        bottom: (screenHeight * 0.035) + 6,
                                        right: screenWidth * 0.04,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: const Color(0xAA2B1810),
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.25),
                                              width: 1,
                                            ),
                                            boxShadow: const [
                                              BoxShadow(
                                                color: Colors.black26,
                                                blurRadius: 6,
                                                offset: Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.zoom_in,
                                                color: Colors.white,
                                                size: 16,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                imagesList.length > 1
                                                    ? "${imagesList.length} photos • Tap to zoom"
                                                    : "Tap to zoom",
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  letterSpacing: 0.2,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          }),
                          Positioned(
                            top: screenHeight * 0.02,
                            left: screenWidth * 0.04,
                            right: screenWidth * 0.04,
                            child: Builder(builder: (context) {
                              final currentUserId =
                                  locator<GlobalService>().getuser()?.userId;
                              final isSelfListing = activePet.donorId != null &&
                                  activePet.donorId == currentUserId;
                              final isDonor =
                                  viewModel.userRole.toLowerCase() == 'donor' && !viewModel.isNgo;

                              return Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  GestureDetector(
                                    onTap: () => Navigator.pop(context),
                                    child: Icon(Icons.arrow_back,
                                        color: Colors.black,
                                        size: screenWidth * 0.07),
                                  ),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      if (isSelfListing)
                                        const YourListingBadge()
                                      else if (activePet.petId != null &&
                                          activePet.petId!.trim().isNotEmpty)
                                        InkWell(
                                      onTap: () async {
                                        if (isDonor && !isSelfListing) {
                                          await showSwitchToAdopterPrompt(
                                              context);
                                          return;
                                        }
                                        if (viewModel.favoriteBusy) return;
                                        if (viewModel.isFavourite) {
                                          viewModel.removeFavourite();
                                        } else {
                                          viewModel.addFavourite();
                                        }
                                      },
                                      child: Icon(Icons.favorite,
                                          color: viewModel.isFavourite
                                              ? Colors.red
                                              : Colors.white,
                                              size: screenWidth * 0.07),
                                    ),
                                      const SizedBox(height: 10),
                                      DownloadPetImageButton(
                                        imageUrl: activePet.image,
                                        petName: activePet.name,
                                        size: screenWidth * 0.055,
                                        backgroundColor: const Color(0x992B1810),
                                        iconColor: const Color(0xFFFFF5EB),
                                      ),
                                    ],
                                  ),
                                ],
                              );
                            }),
                          ),
                          Positioned(
                            top: screenHeight * 0.32,
                            bottom: 0, // adjust to overlap the image a little
                            left: 0,
                            right: 0,
                            child: Container(
                              width: double.infinity,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFFF5EB),
                                borderRadius: BorderRadius.only(
                                  topLeft: Radius.circular(32),
                                  topRight: Radius.circular(32),
                                ),
                              ),
                              padding: EdgeInsets.all(screenWidth * 0.05),
                              child: Material(
                                color: Colors.transparent,
                                child: SingleChildScrollView(
                                  child: info(
                                      screenHeight, screenWidth, viewModel, activePet),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget info(
      double screenHeight, double screenWidth, DetailViewModel viewModel, PetResponse pet) {
    final currentUserId = locator<GlobalService>().getuser()?.userId;
    final userRole = viewModel.userRole.toLowerCase();
    final isOwnerOrDonor =
        (pet.donorId != null && pet.donorId == currentUserId) ||
            userRole == 'admin';
    final isAdopter = userRole == 'adopter' && !viewModel.isNgo;
    final canCheckBreed = !isAdopter && isOwnerOrDonor;
    final isSelfListing = currentUserId != null &&
        pet.donorId != null &&
        pet.donorId == currentUserId;
    final double? distanceKm =
        isSelfListing ? null : locator<CurrentLocation>().distanceToPet(pet);
    final targetPetId = (pet.petId ?? '').trim();
    final isCurrentPet = viewModel.isForPet(pet);
    final petHealth =
        (isCurrentPet && viewModel.loadedHealthPetId == targetPetId)
            ? viewModel.pethealth
            : null;
    final hasMatchingCompatibility =
        isCurrentPet && viewModel.loadedMatchPetId == targetPetId;
    final donorUser =
        (isCurrentPet && viewModel.loadedUserPetId == targetPetId)
            ? viewModel.user
            : null;

    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: screenHeight * 0.02),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                pet.name ?? "Unknown",
                style: TextStyle(
                  fontSize: screenHeight * 0.035,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF522501),
                ),
              ),
              if (pet.isAdoptedClean ||
                  (pet.status ?? '').toLowerCase() == 'adopted' ||
                  pet.isAdopted == true) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.purple.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.purple.shade300),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle, size: 14, color: Colors.purple),
                      SizedBox(width: 4),
                      Text(
                        'Adopted',
                        style: TextStyle(
                          color: Colors.purple,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Spacer(),
              petHealth != null
                  ? Column(
                      children: [
                        ElevatedButton.icon(
                          onPressed: () {
                            petHealth.isViewer = true;
                            viewModel.gotoEdithealth(petHealth);
                          },
                          icon: const Icon(
                            Icons.health_and_safety,
                            color: Colors.white, // Icon color
                            size: 28,
                          ),
                          label: const Text(
                            'Special Pet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.orange, // Button color
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 4,
                          ),
                        )
                      ],
                    )
                  : SizedBox(),
            ],
          ),
          if (pet.isShelterListing == true) ...[
            SizedBox(height: screenHeight * 0.008),
            VerifiedShelterBadge(
              shelterName: pet.shelterName,
            ),
          ],
          SizedBox(height: screenHeight * 0.01),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AdoptionFeeBadge(
                isFree: pet.isFreeAdoption,
                adoptionFeePkr: pet.adoptionFeePkr,
                fullLabel: true,
              ),
              if (pet.isSpecialNeeds) const SpecialNeedsBadge(),
              if (!pet.isFreeAdoption &&
                  pet.feeReason != null &&
                  pet.feeReason!.trim().isNotEmpty)
                Text(
                  'Covers: ${pet.feeReason!.trim()}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF5C3419),
                  ),
                ),
            ],
          ),
          SizedBox(height: screenHeight * 0.005),
          Row(
            children: [
              Icon(Icons.location_on,
                  color: const Color(0xFFF7992C), size: screenWidth * 0.045),
              SizedBox(width: screenWidth * 0.01),
              Expanded(
                child: Text(
                  pet.locationLabel?.trim().isNotEmpty == true
                      ? pet.locationLabel!
                      : (pet.location?.trim().isNotEmpty == true
                          ? pet.location!
                          : "Not Specified"),
                  style: TextStyle(fontSize: screenHeight * 0.02),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (distanceKm != null) ...[
                SizedBox(width: screenWidth * 0.015),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF7700).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    "${distanceKm.toStringAsFixed(1)} km away",
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFD35400),
                    ),
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: screenHeight * 0.02),

          // Thumbnail gallery if multiple photos exist
          Builder(builder: (context) {
            final galleryImages = _extractPetImages(pet);
            if (galleryImages.length <= 1) return const SizedBox.shrink();
            return Padding(
              padding: EdgeInsets.only(bottom: screenHeight * 0.02),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.photo_library_outlined,
                          size: 16, color: Color(0xFF522501)),
                      const SizedBox(width: 6),
                      Text(
                        "Pet Photos (${galleryImages.length})",
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF522501),
                        ),
                      ),
                      const Spacer(),
                      const Text(
                        "Tap to zoom",
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFFF7992C),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 64,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: galleryImages.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        return GestureDetector(
                          onTap: () {
                            ZoomablePetImageViewer.show(
                              context,
                              imageUrls: galleryImages,
                              initialIndex: index,
                              petName: pet.name,
                            );
                          },
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFF7992C),
                                  width: 1.5,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black12,
                                    blurRadius: 4,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: AppNetworkImage(
                                  imageUrl: galleryImages[index],
                                  fit: BoxFit.cover,
                                  placeholder: (context, url) => const Center(
                                    child: CupertinoActivityIndicator(
                                      radius: 8,
                                      color: Color(0xFF522501),
                                    ),
                                  ),
                                  errorWidget: (context, url, error) =>
                                      const Icon(Icons.pets,
                                          size: 20, color: Color(0xFF522501)),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          }),

          // Info Tags Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: _buildInfoTag(
                  screenWidth,
                  screenHeight,
                  "Age",
                  PetAgeFormatter.format(pet, fallback: "N/A"),
                ),
              ),
              SizedBox(width: screenWidth * 0.02),
              Expanded(
                child: _buildInfoTag(
                  screenWidth,
                  screenHeight,
                  "Type",
                  pet.animal ?? "N/A",
                ),
              ),
              SizedBox(width: screenWidth * 0.02),
              Expanded(
                child: _buildInfoTag(
                  screenWidth,
                  screenHeight,
                  "Gender",
                  pet.gender ?? "N/A",
                ),
              ),
              SizedBox(width: screenWidth * 0.02),
              Expanded(
                child: _buildInfoTag(
                  screenWidth,
                  screenHeight,
                  "Breed",
                  pet.breed ?? "N/A",
                ),
              ),
            ],
          ),

          SizedBox(height: screenHeight * 0.03),

          if (pet.isSpecialNeeds) ...[
            SpecialNeedsDetailsCard(details: pet.specialNeedsDetails),
            const SizedBox(height: 16),
          ],

          if (isAdopter)
            XaiCompatibilityCard(
              pet: pet,
              matchData: hasMatchingCompatibility ? viewModel.matchData : null,
              isLoading: !isCurrentPet || viewModel.matchLoading,
              questionnaireRequired:
                  hasMatchingCompatibility && viewModel.questionnaireRequired,
              onRefresh: () {
                if (pet.petId != null) {
                  viewModel.getCompatibility(pet.petId!);
                }
              },
            ),

          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Care & lifestyle'),
            subtitle: const Text('View donor-reported care needs'),
            children: [
              PetCareSummary(
                pet: pet,
                canEdit: isOwnerOrDonor,
              )
            ],
          ),
          if (canCheckBreed)
            const ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('Check breed from a photo'),
              subtitle: Text('Explore AI suggestions and supported breeds'),
              children: [BreedRecognitionPanel()],
            ),
          const SizedBox(height: 12),

          // Pet Location & Distance Map Card
          PetLocationMapCard(
            latitude: pet.latitude,
            longitude: pet.longitude,
            locationLabel: pet.locationLabel ?? pet.location,
            distanceKm: distanceKm,
          ),
          const SizedBox(height: 16),

          // Owner Info Section
          Container(
            padding: EdgeInsets.all(screenWidth * 0.04),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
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
                    CircleAvatar(
                      radius: screenWidth * 0.08,
                      backgroundColor: Colors.grey[200],
                      child: ClipOval(
                        child: AppNetworkImage(
                          imageUrl: donorUser?.profileImage ?? '',
                          fit: BoxFit.cover,
                          width: screenWidth * 0.16,
                          height: screenWidth * 0.16,
                          placeholder: (context, url) => const Center(
                            child: CupertinoActivityIndicator(
                              radius: 12,
                              color: Color(0xFF522501),
                            ),
                          ),
                          errorWidget: (context, url, error) => Image.asset(
                            "assets/images/noprofile.png",
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: screenWidth * 0.04),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pet.ownerName ?? donorUser?.name ?? 'Pet owner',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: const Color(0xFF522501),
                              fontSize: screenHeight * 0.022,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            pet.isShelterListing == true ? "Shelter" : "Owner",
                            style: TextStyle(
                              color: Colors.black87,
                              fontSize: screenHeight * 0.02,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: screenHeight * 0.015),
                Text(
                  pet.description ?? "A Lovely Pet",
                  style: TextStyle(
                    height: 1.4,
                    fontSize: screenHeight * 0.02,
                  ),
                ),
                SizedBox(height: screenHeight * 0.02),
                Builder(builder: (context) {
                  final currentUserId =
                      locator<GlobalService>().getuser()?.userId;
                  final isSelfListing =
                      (pet.donorId != null && pet.donorId == currentUserId) ||
                      (pet.ownerId != null && pet.ownerId == currentUserId);
                  final roleLower = (locator<GlobalService>().activeRole.isNotEmpty
                          ? locator<GlobalService>().activeRole
                          : (locator<GlobalService>().getuser()?.role ?? viewModel.userRole))
                      .toLowerCase();
                  final isAdmin = roleLower == 'admin';
                  final isNgo = !isAdmin &&
                      (viewModel.isNgo ||
                          roleLower == 'ngo' ||
                          locator<GlobalService>().getuser()?.isNgo == true ||
                          (locator<GlobalService>().getuser()?.orgName != null &&
                              locator<GlobalService>()
                                  .getuser()!
                                  .orgName!
                                  .trim()
                                  .isNotEmpty));
                  final isDonor = !isAdmin && !isNgo && roleLower == 'donor';
                  final isAdopter = !isAdmin && !isNgo && (roleLower == 'adopter' || (!isDonor && !isAdmin));
                  final isAdopted = pet.isAdoptedClean ||
                      (pet.status ?? '').toLowerCase() == 'adopted' ||
                      pet.isAdopted == true;
                  final winningAdopterId =
                      (pet.adoptedBy ?? pet.adopterId)?.toString().trim();
                  final bool isAdoptedByYou = isAdopted &&
                      currentUserId != null &&
                      currentUserId.trim().isNotEmpty &&
                      winningAdopterId != null &&
                      winningAdopterId.isNotEmpty &&
                      winningAdopterId == currentUserId.trim();

                  // 1. If pet.status == 'adopted': Show the disabled Adopted • Unavailable (or Adopted by You) status bar
                  if (isAdopted) {
                    final statusText = isAdoptedByYou
                        ? "Adopted by You"
                        : "Adopted • Unavailable";
                    final statusBgColor = isAdoptedByYou
                        ? Colors.green.shade50
                        : const Color(0xFFEFEBE9);
                    final statusBorderColor = isAdoptedByYou
                        ? Colors.green.shade400
                        : const Color(0xFFA1887F);
                    final statusTextColor = isAdoptedByYou
                        ? Colors.green.shade800
                        : const Color(0xFF4E342E);
                    final statusIconColor = isAdoptedByYou
                        ? Colors.green.shade700
                        : const Color(0xFF5D4037);
                    final statusIcon =
                        isAdoptedByYou ? Icons.check_circle : Icons.pets;

                    return SizedBox(
                      width: double.infinity,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          vertical: screenHeight * 0.02,
                          horizontal: screenWidth * 0.09,
                        ),
                        decoration: BoxDecoration(
                          color: statusBgColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: statusBorderColor,
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(statusIcon,
                                color: statusIconColor, size: 24),
                            const SizedBox(width: 8),
                            Text(
                              statusText,
                              style: TextStyle(
                                color: statusTextColor,
                                fontSize: screenHeight * 0.022,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  // 2. Else if pet.ownerId == currentUserId: Show Manage Listing / Edit Pet
                  if (isSelfListing) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (pet.hasIncompleteCareProfile) ...[
                          ActionChip(
                            onPressed: () async {
                              final updated = await locator<NavigationService>()
                                  .pushModalBottom(
                                Routes.pet_edit_modal,
                                data: PetEditModal(
                                  pet: pet,
                                  expandCareProfile: true,
                                ),
                              );
                              if (updated == true && context.mounted) {
                                await viewModel.getData(pet);
                              }
                            },
                            avatar: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 16,
                              color: Color(0xFFE67E00),
                            ),
                            label: const Text(
                              'Complete Care Profile',
                              style: TextStyle(
                                color: Color(0xFF3D1B00),
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
                              ),
                            ),
                            backgroundColor: const Color(0xFFFAF6F0),
                            side: BorderSide(
                              color: const Color(0xFFE67E00)
                                  .withValues(alpha: 0.6),
                            ),
                            shape: const StadiumBorder(),
                          ),
                          const SizedBox(height: 8),
                        ],
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const YourListingBadge(),
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  final updated =
                                      await locator<NavigationService>()
                                          .pushModalBottom(
                                    Routes.pet_edit_modal,
                                    data: PetEditModal(pet: pet),
                                  );
                                  if (updated == true && context.mounted) {
                                    await viewModel.getData(pet);
                                  }
                                },
                                icon: const Icon(
                                  Icons.edit,
                                  size: 17,
                                  color: Color(0xFFFAF6F0),
                                ),
                                label: const Text(
                                  'Edit Pet',
                                  style: TextStyle(
                                    color: Color(0xFFFAF6F0),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF3D1B00),
                                  foregroundColor: const Color(0xFFFAF6F0),
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                    horizontal: 16,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                onPressed: () => confirmAndDeletePetListing(
                                  context,
                                  pet,
                                  closeModalOnSuccess: true,
                                ),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 17,
                                  color: Color(0xFFFAF6F0),
                                ),
                                label: const Text(
                                  'Delete',
                                  style: TextStyle(
                                    color: Color(0xFFFAF6F0),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF3D1B00),
                                  foregroundColor: const Color(0xFFFAF6F0),
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 11,
                                    horizontal: 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }

                  // 3. Fallback for unconverted stray/rescued records without a listed petId
                  if (pet.petId == null || pet.petId!.trim().isEmpty) {
                    return Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        vertical: screenHeight * 0.018,
                        horizontal: screenWidth * 0.05,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF5EB),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFF7992C),
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.radar,
                              color: Color(0xFF522501), size: 20),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Stray Report • ${pet.status ?? 'Reported'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: const Color(0xFF522501),
                                fontSize: screenHeight * 0.019,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  // 4. Else if role == 'adopter' OR role == 'ngo': Always render the full-width Adopt Now bottom button so shelters can contact the donor and initiate shelter intake/adoption
                  if (isAdopter || isNgo) {
                    final currentUser = locator<GlobalService>().getuser();
                    final isAdoptionRestricted =
                        currentUser?.isLessTrusted == true;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isAdoptionRestricted) ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEE2E2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFB91C1C).withValues(alpha: 0.4),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(Icons.gpp_bad_rounded,
                                        color: Color(0xFFB91C1C), size: 18),
                                    SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Adoption Requests Locked',
                                        style: TextStyle(
                                          color: Color(0xFFB91C1C),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'New adoptions are locked because your account is marked Less Trusted due to a post-adoption check-in overdue by 7+ days.',
                                  style: TextStyle(
                                    color: Color(0xFF7F1D1D),
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      locator<NavigationService>().pushNamed(
                                        Routes.postAdoptionCheckups,
                                        data: null,
                                        args: TransitionType.fade,
                                      );
                                    },
                                    icon: const Icon(Icons.fact_check_outlined,
                                        size: 16),
                                    label: const Text('Go to Welfare Checkups'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFF5D1F00),
                                      side: const BorderSide(
                                          color: Color(0xFF5D1F00)),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: isAdoptionRestricted
                                ? null
                                : () async {
                                    viewModel.gotoMessage();
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF7992C),
                              disabledBackgroundColor: Colors.grey.shade400,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: EdgeInsets.symmetric(
                                vertical: screenHeight * 0.022,
                                horizontal: screenWidth * 0.09,
                              ),
                            ),
                            child: Text(
                              isAdoptionRestricted
                                  ? "Adoption Restricted"
                                  : "Adopt Now",
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: screenHeight * 0.02,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  // 4. Else (admin or donor viewing another user's pet): Hide Adopt Now
                  return const SizedBox.shrink();
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildInfoTag(
    double screenWidth,
    double screenHeight,
    String title,
    String value,
  ) {
    return Container(
      padding: EdgeInsets.symmetric(
        vertical: screenHeight * 0.01,
        horizontal: screenWidth * 0.015,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(screenWidth * 0.04),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: screenHeight * 0.018,
              fontWeight: FontWeight.w600,
              color: Color(0xFF522501),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: screenHeight * 0.017,
              color: Colors.black,
            ),
          ),
        ],
      ),
    );
  }
}
