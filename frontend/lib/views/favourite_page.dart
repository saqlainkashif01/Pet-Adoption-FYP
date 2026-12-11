import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/app_back_button.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:petadoption/custom_widgets/adoption_fee_section.dart';
import 'package:petadoption/custom_widgets/special_needs_section.dart';
import 'package:petadoption/custom_widgets/mode_switch_prompt.dart';
import 'package:petadoption/custom_widgets/stateful_wrapper.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/helpers/pet_age_formatter.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:provider/provider.dart';
import '../helpers/constants.dart';
import '../viewModel/favourite_viewmodel.dart';
import '../viewModel/home_view_model.dart';

class FavouritePage extends StatefulWidget {
  final VoidCallback? onBack;
  final VoidCallback? onExplore;
  final String title;

  const FavouritePage({
    super.key,
    this.onBack,
    this.onExplore,
    this.title = 'Favourites',
  });

  @override
  State<FavouritePage> createState() => _FavouritePageState();
}

class _FavouritePageState extends State<FavouritePage> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _handleBack(BuildContext context) {
    if (widget.onBack != null) {
      widget.onBack!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      try {
        context.read<HomeViewModel>().tabIndex = 2;
      } catch (_) {}
    }
  }

  void _handleExplore(BuildContext context) {
    if (widget.onExplore != null) {
      widget.onExplore!();
    } else {
      try {
        context.read<HomeViewModel>().tabIndex = 2;
      } catch (_) {}
    }
  }

  Widget _buildHeaderBanner(BuildContext context) {
    final bool canPop = ModalRoute.of(context)?.canPop ?? false;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        gradient: appBarGradient,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (canPop)
            Positioned(
              left: 8,
              child: AppBackButton(
                color: Colors.white,
                onPressed: () => _handleBack(context),
              ),
            ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: canPop ? 48.0 : 16.0),
            child: Text(
              widget.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<FavouriteViewmodel>();

    return StatefulWrapper(
      onInit: () => viewModel.getFavourites(),
      onDispose: () {},
      child: Scaffold(
        backgroundColor: const Color(0xFFFBF8F5),
        body: SafeArea(
          child: Column(
            children: [
              _buildHeaderBanner(context),

              // Clean Search Field
              _buildSearchBar(viewModel),

              // Simple Filter Row (All, Dog, Cat, Bird)
              _buildSpeciesFilterChips(viewModel),

              // Pet List or Empty State
              Expanded(
                child: _buildBodyContent(context, viewModel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Clean rounded search input with subtle neutral border and clear × button
  Widget _buildSearchBar(FavouriteViewmodel viewModel) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _searchController,
        builder: (context, value, _) {
          return TextField(
            controller: _searchController,
            onChanged: viewModel.filterFavourites,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF2C1810),
            ),
            decoration: InputDecoration(
              hintText: "Search by Name",
              hintStyle: TextStyle(
                color: Colors.grey.shade500,
                fontSize: 14,
              ),
              prefixIcon: Icon(
                Icons.search,
                color: Colors.grey.shade600,
                size: 20,
              ),
              suffixIcon: value.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(
                        Icons.close,
                        size: 18,
                      ),
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchController.clear();
                        viewModel.filterFavourites('');
                      },
                    )
                  : null,
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: Colors.grey.shade300,
                  width: 1,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: Color(0xFF5D2E14),
                  width: 1.5,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Simple species filter chips with clean text labels and warm-brown selected state
  Widget _buildSpeciesFilterChips(FavouriteViewmodel viewModel) {
    const speciesList = ['All', 'Dog', 'Cat', 'Bird'];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        children: speciesList.map((species) {
          final isSelected =
              viewModel.selectedSpecies.toLowerCase() == species.toLowerCase();

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => viewModel.setSpeciesFilter(species),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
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
                  species,
                  style: TextStyle(
                    fontSize: 13,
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

  /// Body content: loading, empty state, or clean cards
  Widget _buildBodyContent(BuildContext context, FavouriteViewmodel viewModel) {
    if (viewModel.filteredFavourite == null) {
      return const Center(
        child: CupertinoActivityIndicator(
          radius: 16,
          color: Color(0xFF3E2723),
        ),
      );
    }

    if (viewModel.filteredFavourite!.isEmpty) {
      final hasNoFavouritesAtAll = (viewModel.favourites ?? []).isEmpty;
      return _buildEmptyState(context, viewModel, hasNoFavouritesAtAll);
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: viewModel.filteredFavourite!.length,
      itemBuilder: (context, index) {
        final fav = viewModel.filteredFavourite![index];
        final pet = fav.pet;
        if (pet == null) return const SizedBox.shrink();

        return Dismissible(
          key: Key(pet.petId ?? index.toString()),
          direction: DismissDirection.endToStart,
          background: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.red.shade600,
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.centerRight,
            child: const Icon(Icons.delete_outline_rounded,
                color: Colors.white, size: 24),
          ),
          confirmDismiss: (_) async {
            final ok = await viewModel.deleteFavourites(pet.petId!);
            if (ok && context.mounted) {
              _showRemovedSnackbar(context, pet.name);
            }
            return ok;
          },
          child: _buildPetCard(context, viewModel, pet),
        );
      },
    );
  }

  /// Clean & Grounded Pet Card
  Widget _buildPetCard(
    BuildContext context,
    FavouriteViewmodel viewModel,
    dynamic pet,
  ) {
    // Breed & species subtitle (e.g., Bengal • Cat)
    final rawBreed = (pet.breed as String?)?.trim() ?? '';
    final rawSpecies = (pet.animal as String?)?.trim() ?? '';
    final breed = rawBreed.isNotEmpty ? rawBreed : 'Unknown Breed';
    final breedSubtitle =
        rawSpecies.isNotEmpty && rawSpecies.toLowerCase() != breed.toLowerCase()
            ? '$breed • $rawSpecies'
            : breed;

    // Age & gender subtitle (e.g., 2 yrs • Male)
    final ageText = PetAgeFormatter.formatValue(
      pet.age,
      ageDisplay: pet.ageDisplay as String?,
      fallback: 'Age unknown',
    );

    final gender = ((pet.gender as String?) ?? 'Unknown').trim();
    final metaSubtitle = gender.isNotEmpty && gender.toLowerCase() != 'unknown'
        ? '$ageText • $gender'
        : ageText;

    return GestureDetector(
      onTap: () async {
        await viewModel.gotoDetail(pet);
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.brown.withOpacity(0.12),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Rounded square pet thumbnail on the left
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: AppNetworkImage(
                  imageUrl: pet.image ?? '',
                  height: 84,
                  width: 84,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => const SizedBox(
                    height: 84,
                    width: 84,
                    child: Center(
                      child: CupertinoActivityIndicator(
                        radius: 12,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                  ),
                  errorWidget: (context, url, error) => Image.asset(
                    'assets/images/icon.png',
                    height: 84,
                    width: 84,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),

            // Pet details in the middle
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pet.name ?? "Unknown",
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2C1810),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (pet.isShelterListing == true) ...[
                      const SizedBox(height: 3),
                      VerifiedShelterBadge(
                        shelterName: pet.shelterName,
                        compact: true,
                      ),
                    ],
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        AdoptionFeeBadge(
                          isFree: pet.isFreeAdoption,
                          adoptionFeePkr: pet.adoptionFeePkr,
                        ),
                        if (pet.isSpecialNeeds)
                          const SpecialNeedsBadge(compact: true),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      breedSubtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.brown.shade700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      metaSubtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.brown.shade500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),

            // Simple red heart icon button on the right
            Builder(
              builder: (context) {
                final currentUserId =
                    locator<GlobalService>().getuser()?.userId;
                final isOwnPet =
                    pet.donorId != null && pet.donorId == currentUserId;
                if (isOwnPet) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8.0),
                    child: YourListingBadge(compact: true),
                  );
                }

                final isFav = viewModel.isFavourite(pet.petId ?? '');
                final isBusy = viewModel.isUpdating(pet.petId ?? '');

                return IconButton(
                  icon: isBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CupertinoActivityIndicator(
                            radius: 8,
                            color: Colors.red,
                          ),
                        )
                      : Icon(
                          isFav ? Icons.favorite : Icons.favorite_border,
                          color: isFav ? Colors.red : Colors.grey,
                          size: 24,
                        ),
                  tooltip: 'Remove from favourites',
                  onPressed: isBusy
                      ? null
                      : () async {
                          if (isFav) {
                            final ok =
                                await viewModel.deleteFavourites(pet.petId!);
                            if (ok && context.mounted) {
                              _showRemovedSnackbar(context, pet.name);
                            }
                          } else {
                            await viewModel.addFavourites(pet.petId!);
                          }
                        },
                );
              },
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }

  /// Clean Empty State
  Widget _buildEmptyState(
    BuildContext context,
    FavouriteViewmodel viewModel,
    bool hasNoFavouritesAtAll,
  ) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasNoFavouritesAtAll
                  ? Icons.favorite_border_rounded
                  : Icons.search_off_rounded,
              size: 52,
              color: Colors.brown.shade300,
            ),
            const SizedBox(height: 14),
            Text(
              hasNoFavouritesAtAll
                  ? "No favourites found."
                  : "No matching pets found",
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2C1810),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasNoFavouritesAtAll
                  ? "Explore available pets and tap the heart icon to save your favourites."
                  : "No saved pets match your current search or category filter.",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: Colors.brown.shade600,
              ),
            ),
            const SizedBox(height: 18),
            if (hasNoFavouritesAtAll)
              ElevatedButton(
                onPressed: () => _handleExplore(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF5D2E14),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 11),
                ),
                child: const Text('Explore Pets'),
              )
            else
              OutlinedButton(
                onPressed: () {
                  _searchController.clear();
                  viewModel.resetFilter();
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF5D2E14),
                  side: const BorderSide(color: Color(0xFF5D2E14)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                ),
                child: const Text('Reset Filters'),
              ),
          ],
        ),
      ),
    );
  }

  void _showRemovedSnackbar(BuildContext context, String? petName) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.favorite_border, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${petName ?? "Pet"} removed from favourites',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        backgroundColor: const Color(0xFF3E2723),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
