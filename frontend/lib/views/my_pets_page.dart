import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:petadoption/custom_widgets/delete_pet_dialog.dart';
import 'package:petadoption/custom_widgets/special_needs_section.dart';
import 'package:petadoption/custom_widgets/mode_switch_prompt.dart';
import 'package:petadoption/custom_widgets/stateful_wrapper.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/helpers/pet_age_formatter.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/models/response_models/stray_report.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/my_pets_view_model.dart';
import 'package:provider/provider.dart';

class MyPetsPage extends StatefulWidget {
  final bool? isNgo;
  final String? title;

  const MyPetsPage({
    super.key,
    this.isNgo,
    this.title,
  });

  @override
  State<MyPetsPage> createState() => _MyPetsPageState();
}

class _MyPetsPageState extends State<MyPetsPage> {
  final TextEditingController _searchController = TextEditingController();
  final Color darkBrown = const Color(0xFF3E2723);
  final Gradient appBarGradient = const LinearGradient(
    colors: [Color(0xFF3D1B00), Color(0xFFFF7700)],
  );

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<MyPetsViewModel>();
    final isNgoUser = widget.isNgo ??
        (locator<GlobalService>().getuser()?.isNgo == true ||
            locator<GlobalService>().activeRole.toLowerCase() == 'ngo');
    final String pageTitle =
        widget.title ?? (isNgoUser ? 'Shelter Pets' : 'My Pets');
    final String searchHint =
        isNgoUser ? 'Search shelter pets...' : 'Search my pets...';

    return StatefulWrapper(
      onInit: () => viewModel.fetchMyPets(),
      onDispose: () {},
      child: Scaffold(
        backgroundColor: const Color(0xfffbf9f6),
        body: Column(
          children: [
            // Gradient Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 20),
              decoration: BoxDecoration(
                gradient: appBarGradient,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.pets,
                      color: Colors.white,
                      size: 28,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      pageTitle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Top action bar: Search & Add Pet
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: viewModel.filterPets,
                      decoration: InputDecoration(
                        hintText: searchHint,
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  viewModel.filterPets('');
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),
                  ),
                  if (!isNgoUser) ...[
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed: viewModel.openAddPet,
                      icon: const Icon(Icons.add, size: 20),
                      label: const Text(
                        'Add Pet',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF532406),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 3,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            if (!isNgoUser)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                child: InkWell(
                  onTap: () {
                    locator<NavigationService>().pushNamed(
                      Routes.previouslyDonatedPets,
                      data: null,
                      args: TransitionType.slideRight,
                    );
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF9B04).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: const Color(0xFFFF9B04).withOpacity(0.4)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.assignment_return_outlined,
                            color: Color(0xFF532406), size: 18),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Previously Donated Pets & Return Requests',
                            style: TextStyle(
                              color: Color(0xFF532406),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios_rounded,
                            size: 13, color: Color(0xFF532406)),
                      ],
                    ),
                  ),
                ),
              ),

            // Status filter chips (All Pets, Live Pets, Adopted Pets for Donor; All Pets, Listed Pets, Rescued Pets, Adopted Pets for NGO)
            _buildStatusFilterChips(viewModel, isNgoUser: isNgoUser),

            // Body list or empty / loading state
            Expanded(
              child: RefreshIndicator(
                onRefresh: viewModel.fetchMyPets,
                child: _buildBody(viewModel, isNgoUser: isNgoUser),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusFilterChips(MyPetsViewModel viewModel,
      {required bool isNgoUser}) {
    final filters = isNgoUser
        ? const ['All Pets', 'Listed Pets', 'Rescued Pets', 'Adopted Pets']
        : const ['All Pets', 'Live Pets', 'Adopted Pets'];

    if (!filters.contains(viewModel.statusFilter)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !filters.contains(viewModel.statusFilter)) {
          viewModel.setStatusFilter('All Pets');
        }
      });
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: filters.map((filter) {
          final isSelected = viewModel.statusFilter == filter;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => viewModel.setStatusFilter(filter),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF5D2E14) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF5D2E14)
                        : Colors.grey.shade300,
                    width: 1,
                  ),
                ),
                child: Text(
                  filter,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.normal,
                    color: isSelected ? Colors.white : const Color(0xFF4A3525),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildBody(MyPetsViewModel viewModel, {required bool isNgoUser}) {
    if (viewModel.busy) {
      return const Center(
        child: CupertinoActivityIndicator(
          radius: 16,
          color: Color(0xFF3E2723),
        ),
      );
    }

    if (viewModel.statusFilter == 'Rescued Pets') {
      final strays = viewModel.filteredRescuedStrays;
      if (strays == null || strays.isEmpty) {
        final hasSearchQuery = viewModel.searchQuery.trim().isNotEmpty;
        final String emptyTitle = hasSearchQuery
            ? 'No rescued pets match your search.'
            : 'No rescued pets yet';
        final String emptySubtitle = hasSearchQuery
            ? 'Try searching with a different species or breed.'
            : 'Strays rescued by your shelter from the Rescue Radar will appear here.';

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.12),
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: const Color(0xfff6c85f).withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.shield_outlined,
                        size: 64,
                        color: Color(0xFF532406),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      emptyTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      emptySubtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.black54,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }

      return ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: strays.length,
        itemBuilder: (context, index) {
          final report = strays[index];
          return _buildRescuedPetCard(report, viewModel);
        },
      );
    }

    final pets = viewModel.filteredPets;
    if (pets == null || pets.isEmpty) {
      final hasSearchQuery = viewModel.searchQuery.trim().isNotEmpty;
      final String emptyTitle;
      final String emptySubtitle;

      if (hasSearchQuery) {
        emptyTitle = 'No listed pets match your search.';
        emptySubtitle = 'Try searching with a different name or breed.';
      } else if (viewModel.statusFilter == 'Adopted Pets') {
        emptyTitle = 'No adopted pets yet';
        emptySubtitle = isNgoUser
            ? 'Pets adopted from your shelter will appear here.'
            : 'Pets adopted from your listings will appear here.';
      } else if (viewModel.statusFilter == 'Live Pets') {
        emptyTitle = 'No live pets yet';
        emptySubtitle = 'Pets you list for adoption will appear here.';
      } else if (viewModel.statusFilter == 'Listed Pets') {
        emptyTitle = 'No listed pets found';
        emptySubtitle =
            'List a pet for adoption to help them find a loving and caring home.';
      } else {
        emptyTitle = 'No pets listed yet';
        emptySubtitle =
            'List a pet for adoption to help them find a loving and caring home.';
      }

      final showAddPetButton = !hasSearchQuery &&
          (viewModel.statusFilter == 'All Pets' ||
              viewModel.statusFilter == 'Listed Pets' ||
              viewModel.statusFilter == 'Live Pets');

      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.12),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xfff6c85f).withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.pets,
                      size: 64,
                      color: Color(0xFF532406),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    emptyTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF3E2723),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    emptySubtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.black54,
                      height: 1.4,
                    ),
                  ),
                  if (showAddPetButton) ...[
                    const SizedBox(height: 22),
                    ElevatedButton.icon(
                      onPressed: viewModel.openAddPet,
                      icon: const Icon(Icons.add, size: 22),
                      label: const Text(
                        'Add Pet',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF532406),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 28, vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      itemCount: pets.length,
      itemBuilder: (context, index) {
        final pet = pets[index];
        return _buildPetCard(pet, viewModel);
      },
    );
  }

  Widget _buildPetCard(PetResponse pet, MyPetsViewModel viewModel) {
    final statusColor = viewModel.getStatusColor(pet.isApproved);
    final isApproved = pet.isApprovedClean;
    final isRejected = pet.isRejectedClean;
    final isLive = pet.isLive ?? false;
    final isAdopted = pet.isAdoptedClean;

    final String liveBadgeText;
    final Color liveBadgeColor;
    if (isAdopted) {
      liveBadgeText = 'Adopted';
      liveBadgeColor = Colors.purple;
    } else if (isApproved) {
      liveBadgeText = isLive ? 'Live' : 'Not published';
      liveBadgeColor = isLive ? Colors.green : Colors.blueGrey;
    } else if (isRejected) {
      liveBadgeText = 'Needs changes';
      liveBadgeColor = Colors.red;
    } else {
      liveBadgeText = 'Awaiting approval';
      liveBadgeColor = Colors.orange;
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 2.5,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => viewModel.openPetDetail(pet),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Photo
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: pet.image != null && pet.image!.isNotEmpty
                        ? AppNetworkImage(
                            imageUrl: pet.image!,
                            width: 85,
                            height: 85,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              width: 85,
                              height: 85,
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.pets, color: Colors.grey),
                            ),
                            errorWidget: (_, __, ___) => Image.asset(
                              'assets/images/nopet.png',
                              width: 85,
                              height: 85,
                              fit: BoxFit.cover,
                            ),
                          )
                        : Image.asset(
                            'assets/images/nopet.png',
                            width: 85,
                            height: 85,
                            fit: BoxFit.cover,
                          ),
                  ),
                  const SizedBox(width: 14),

                  // Name, Status Badges, Details
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pet.name ?? 'Unnamed Pet',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF3E2723),
                          ),
                        ),
                        if (pet.isShelterListing == true) ...[
                          const SizedBox(height: 4),
                          VerifiedShelterBadge(
                            shelterName: pet.shelterName,
                            compact: true,
                          ),
                        ],
                        const SizedBox(height: 6),

                        // Badges: Approval status & Live status
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            // Approval Badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: statusColor.withValues(alpha: 0.6)),
                              ),
                              child: Text(
                                isApproved
                                    ? 'Approved'
                                    : (isRejected ? 'Rejected' : 'Pending'),
                                style: TextStyle(
                                  color: statusColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),

                            // Live Status Badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: liveBadgeColor.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: liveBadgeColor.withValues(alpha: 0.6),
                                ),
                              ),
                              child: Text(
                                liveBadgeText,
                                style: TextStyle(
                                  color: liveBadgeColor == Colors.green
                                      ? Colors.green.shade800
                                      : (liveBadgeColor == Colors.orange
                                          ? Colors.orange.shade900
                                          : (liveBadgeColor == Colors.purple
                                              ? Colors.purple.shade800
                                              : (liveBadgeColor == Colors.red
                                                  ? Colors.red.shade800
                                                  : Colors.blueGrey.shade800))),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            if (pet.isSpecialNeeds)
                              const SpecialNeedsBadge(compact: true),
                          ],
                        ),
                        const SizedBox(height: 6),

                        // Details (Breed, Age, Gender)
                        Text(
                          '${pet.breed ?? pet.animal ?? "Unknown"} • ${PetAgeFormatter.format(pet, fallback: "Age N/A")} • ${pet.gender ?? ""}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black87,
                          ),
                        ),
                        if (pet.location != null &&
                            pet.location!.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(Icons.location_on,
                                  size: 12, color: Colors.black45),
                              const SizedBox(width: 2),
                              Expanded(
                                child: Text(
                                  pet.location!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.black54,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),

              // Rejection reason notice if rejected
              if (pet.rejectionReason != null &&
                  pet.rejectionReason!.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Text(
                    'Rejection Note: ${pet.rejectionReason}',
                    style: TextStyle(
                      color: Colors.red.shade800,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 6),

              // Bottom Actions: Complete Care Profile (if incomplete), View Detail & Manage/Edit
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (!isAdopted && pet.hasIncompleteCareProfile)
                      ActionChip(
                        onPressed: () => viewModel.openEditPet(
                          pet,
                          expandCareProfile: true,
                        ),
                        avatar: const Icon(
                          Icons.auto_awesome_rounded,
                          size: 15,
                          color: Color(0xFFE67E00),
                        ),
                        label: const Text(
                          'Complete Care Profile',
                          style: TextStyle(
                            color: Color(0xFF3D1B00),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        backgroundColor: const Color(0xFFFAF6F0),
                        side: BorderSide(
                          color: const Color(0xFFE67E00).withValues(alpha: 0.6),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                      ),
                    OutlinedButton.icon(
                      onPressed: () {
                        locator<NavigationService>().pushNamed(
                          Routes.adoptionPipeline,
                          data: {
                            'petId': pet.petId,
                            'petName': pet.name,
                            'initialTab': 0,
                          },
                          args: TransitionType.slideRight,
                        );
                      },
                      icon: const Icon(Icons.assignment_outlined, size: 16),
                      label: const Text('View Requests'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFE67E00),
                        side: const BorderSide(color: Color(0xFFE67E00)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => viewModel.openPetDetail(pet),
                      icon: const Icon(Icons.visibility, size: 16),
                      label: const Text('View Detail'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF532406),
                        side: const BorderSide(color: Color(0xFF532406)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => viewModel.openEditPet(pet),
                      icon: const Icon(Icons.edit, size: 16),
                      label: const Text('Manage / Edit'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF3D1B00),
                        foregroundColor: const Color(0xFFFAF6F0),
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                      ),
                    ),
                    if (!isAdopted &&
                        (pet.status ?? '').trim().toLowerCase() != 'adopted' &&
                        (pet.donorId == null ||
                            pet.donorId ==
                                locator<GlobalService>().getuser()?.userId))
                      FilledButton.icon(
                        onPressed: () =>
                            confirmAndDeletePetListing(context, pet),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 16,
                          color: Color(0xFFFAF6F0),
                        ),
                        label: const Text(
                          'Delete',
                          style: TextStyle(color: Color(0xFFFAF6F0)),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF3D1B00),
                          foregroundColor: const Color(0xFFFAF6F0),
                          shape: const StadiumBorder(),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRescuedPetCard(StrayReport report, MyPetsViewModel viewModel) {
    final photoUrl = report.rescueProofUrl ?? report.photoUrl;
    final String badgeText;
    final Color badgeColor;

    if (report.isListedForAdoption) {
      badgeText = 'Listed for Adoption';
      badgeColor = Colors.purple;
    } else if (report.isRescued) {
      badgeText = 'Rescued';
      badgeColor = Colors.green;
    } else if (report.isClaimed) {
      badgeText = 'Claimed for Rescue';
      badgeColor = Colors.blue;
    } else {
      badgeText = report.status;
      badgeColor = Colors.orange;
    }

    final canListForAdoption = !report.isListedForAdoption;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 2.5,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => viewModel.openRescuedStrayDetail(report),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Photo
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: photoUrl != null && photoUrl.trim().isNotEmpty
                      ? AppNetworkImage(
                          imageUrl: photoUrl,
                          width: 85,
                          height: 85,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                            width: 85,
                            height: 85,
                            color: Colors.grey.shade200,
                            child: const Icon(Icons.pets, color: Colors.grey),
                          ),
                          errorWidget: (_, __, ___) => Image.asset(
                            'assets/images/nopet.png',
                            width: 85,
                            height: 85,
                            fit: BoxFit.cover,
                          ),
                        )
                      : Image.asset(
                          'assets/images/nopet.png',
                          width: 85,
                          height: 85,
                          fit: BoxFit.cover,
                        ),
                ),
                const SizedBox(width: 14),

                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${report.species} ${report.detectedBreed != null ? '• ${report.detectedBreed}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF3E2723),
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Status badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: badgeColor.withValues(alpha: 0.6),
                          ),
                        ),
                        child: Text(
                          badgeText,
                          style: TextStyle(
                            color: badgeColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Location
                      if (report.locationLabel != null &&
                          report.locationLabel!.trim().isNotEmpty) ...[
                        Row(
                          children: [
                            const Icon(Icons.location_on,
                                size: 13, color: Color(0xFFFF7700)),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                report.locationLabel!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),

            // Rescue notes / description
            if (report.description != null &&
                report.description!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                report.description!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.black87,
                  height: 1.3,
                ),
              ),
            ],

            // Action button row: "List for Adoption"
            if (canListForAdoption) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ElevatedButton.icon(
                    onPressed: () =>
                        viewModel.openListForAdoptionForm(report),
                    icon: const Icon(Icons.pets, size: 16, color: Colors.white),
                    label: const Text(
                      'List for Adoption',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF5D2E14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      elevation: 2,
                    ),
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 10),
              const Row(
                children: [
                  Icon(Icons.check_circle, size: 14, color: Colors.purple),
                  SizedBox(width: 4),
                  Text(
                    'In Adoption Pipeline',
                    style: TextStyle(
                      color: Colors.purple,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        ),
      ),
    );
  }
}
