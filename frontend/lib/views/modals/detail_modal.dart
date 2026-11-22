import 'package:flutter/cupertino.dart';
import 'package:petadoption/custom_widgets/mode_switch_prompt.dart';
import '../../custom_widgets/breed_recognition_panel.dart';
import '../../custom_widgets/pet_care_summary.dart';
import '../../custom_widgets/pet_location_map_card.dart';
import '../../custom_widgets/xai_compatibility_card.dart';
import '../../helpers/locator.dart';
import '../../services/global_service.dart';
import '../../services/navigation_service.dart';
import 'admin_modals/pet_edit_modal.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:provider/provider.dart';
import '../../custom_widgets/appwidget.dart';
import '../../custom_widgets/stateful_wrapper.dart';
import '../../viewModel/detail_view_model.dart';

class DetailModal extends StatelessWidget {
  final PetResponse pet;
  DetailModal({super.key, required this.pet});
  final scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    DetailViewModel viewModel = context.watch<DetailViewModel>();
    final activePet = viewModel.pet ?? pet;

    return StatefulWrapper(
      onInit: () async => await viewModel.getData(pet),
      onDispose: () {},
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: const Color(0xFFFFF5EB),
        extendBody: true,
        body: (viewModel.isLoading && viewModel.pet == null)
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
                          ClipRRect(
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(screenWidth * 0.04),
                              topRight: Radius.circular(screenWidth * 0.04),
                            ),
                            child: AppNetworkImage(
                              imageUrl: activePet.image ?? '',
                              height: screenHeight * 0.35,
                              width: screenWidth,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => const Center(
                                child: CupertinoActivityIndicator(
                                  radius: 14,
                                  color: Color(0xFF522501),
                                ),
                              ),
                              errorWidget: (context, url, error) =>
                                  AppWidget.imageLoad(),
                            ),
                          ),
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
                                children: [
                                  GestureDetector(
                                    onTap: () => Navigator.pop(context),
                                    child: Icon(Icons.arrow_back,
                                        color: Colors.black,
                                        size: screenWidth * 0.07),
                                  ),
                                  if (isSelfListing)
                                    const YourListingBadge()
                                  else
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
              viewModel.pethealth != null
                  ? Column(
                      children: [
                        ElevatedButton.icon(
                          onPressed: () {
                            viewModel.pethealth!.isViewer = true;
                            viewModel.gotoEdithealth(viewModel.pethealth!);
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
              if (pet.distanceKm != null) ...[
                SizedBox(width: screenWidth * 0.015),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF7700).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    "${pet.distanceKm!.toStringAsFixed(1)} km away",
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

          // Info Tags Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: _buildInfoTag(
                  screenWidth,
                  screenHeight,
                  "Age",
                  pet.age?.toString() ?? "N/A",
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

          if (isAdopter)
            XaiCompatibilityCard(
              pet: pet,
              matchData: viewModel.matchData,
              isLoading: viewModel.matchLoading,
              questionnaireRequired: viewModel.questionnaireRequired,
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
            distanceKm: pet.distanceKm,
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
                          imageUrl: viewModel.user?.profileImage ?? '',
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pet.ownerName ?? viewModel.user?.name ?? 'Pet owner',
                          style: TextStyle(
                            color: const Color(0xFF522501),
                            fontSize: screenHeight * 0.022,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          "Owner",
                          style: TextStyle(
                            color: Colors.black87,
                            fontSize: screenHeight * 0.02,
                          ),
                        ),
                      ],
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
                      pet.donorId != null && pet.donorId == currentUserId;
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
                  final isAdopted = pet.isAdoptedClean ||
                      (pet.status ?? '').toLowerCase() == 'adopted' ||
                      pet.isAdopted == true;

                  if (isSelfListing) {
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const YourListingBadge(),
                        if (isAdopted) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.purple.shade50,
                              borderRadius: BorderRadius.circular(12),
                              border:
                                  Border.all(color: Colors.purple.shade300),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle,
                                    size: 14, color: Colors.purple),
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
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          onPressed: () async {
                            await locator<NavigationService>().pushModalBottom(
                              Routes.pet_edit_modal,
                              data: PetEditModal(pet: pet),
                            );
                          },
                          icon: const Icon(Icons.edit,
                              size: 18, color: Colors.white),
                          label: const Text(
                            'Edit Listing',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF522501),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: EdgeInsets.symmetric(
                              vertical: screenHeight * 0.02,
                              horizontal: screenWidth * 0.06,
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  if (isAdopted) {
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                            vertical: screenHeight * 0.02,
                            horizontal: screenWidth * 0.09,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.purple.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.purple.shade400,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.check_circle,
                                  color: Colors.purple, size: 24),
                              const SizedBox(width: 8),
                              Text(
                                "Adopted",
                                style: TextStyle(
                                  color: Colors.purple.shade700,
                                  fontSize: screenHeight * 0.022,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }

                  // Hide Adopt Now button when user is NGO or Admin
                  if (isNgo || isAdmin) {
                    return const SizedBox.shrink();
                  }

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ElevatedButton(
                        onPressed: () async {
                          if (isDonor && !isSelfListing) {
                            await showSwitchToAdopterPrompt(context);
                            return;
                          }
                          viewModel.gotoMessage();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF7992C),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: EdgeInsets.symmetric(
                            vertical: screenHeight * 0.03,
                            horizontal: screenWidth * 0.09,
                          ),
                        ),
                        child: Text(
                          isDonor
                              ? "Contact Owner"
                              : "Adopt Now",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: screenHeight * 0.02,
                          ),
                        ),
                      ),
                    ],
                  );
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
