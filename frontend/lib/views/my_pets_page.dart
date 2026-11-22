import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:petadoption/custom_widgets/mode_switch_prompt.dart';
import 'package:petadoption/custom_widgets/stateful_wrapper.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/services/global_service.dart';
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
              ),
            ),

            // Status filter chips for NGO (All Pets, Listed Pets, Adopted Pets)
            if (isNgoUser) _buildStatusFilterChips(viewModel),

            // Body list or empty / loading state
            Expanded(
              child: RefreshIndicator(
                onRefresh: viewModel.fetchMyPets,
                child: _buildBody(viewModel),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusFilterChips(MyPetsViewModel viewModel) {
    const filters = ['All Pets', 'Listed Pets', 'Adopted Pets'];

    return Padding(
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

  Widget _buildBody(MyPetsViewModel viewModel) {
    if (viewModel.busy) {
      return const Center(
        child: CupertinoActivityIndicator(
          radius: 16,
          color: Color(0xFF3E2723),
        ),
      );
    }

    final pets = viewModel.filteredPets;
    if (pets == null || pets.isEmpty) {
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
                    padding: const EdgeInsets.all(20),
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
                    viewModel.searchQuery.isNotEmpty
                        ? 'No listed pets match your search.'
                        : (viewModel.statusFilter != 'All Pets'
                            ? 'No ${viewModel.statusFilter.toLowerCase()} found'
                            : 'No pets listed yet'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF3E2723),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    viewModel.searchQuery.isNotEmpty
                        ? 'Try searching with a different name or breed.'
                        : (viewModel.statusFilter != 'All Pets'
                            ? 'Try selecting a different status filter above.'
                            : 'List a pet for adoption to help them find a loving and caring home.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.black54,
                    ),
                  ),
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
                          ],
                        ),
                        const SizedBox(height: 6),

                        // Details (Breed, Age, Gender)
                        Text(
                          '${pet.breed ?? pet.animal ?? "Unknown"} • ${pet.age != null ? "${pet.age} yrs" : "Age N/A"} • ${pet.gender ?? ""}',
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

              // Bottom Actions: Manage/Edit & View
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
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
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => viewModel.openEditPet(pet),
                    icon: const Icon(Icons.edit, size: 16),
                    label: const Text('Manage / Edit'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF532406),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
