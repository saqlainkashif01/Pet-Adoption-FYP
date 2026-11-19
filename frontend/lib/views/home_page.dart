import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:petadoption/custom_widgets/mode_switch_prompt.dart';
import 'package:petadoption/custom_widgets/lifestyle_recommendations.dart';
import 'package:petadoption/custom_widgets/stateful_wrapper.dart';
import 'package:petadoption/helpers/api_error_helper.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/home_view_model.dart';
import 'package:petadoption/viewModel/stray_view_model.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<HomeViewModel>();
    final isDonor = vm.userRole.toLowerCase() == 'donor';
    final isNgo = vm.isNgo;

    return StatefulWrapper(
      onInit: () {
        vm.getPets();
        context.read<StrayViewModel>().fetchStrays();
      },
      onDispose: () {},
      child: Scaffold(
        backgroundColor: Colors.white,
        body: RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              vm.getPets(),
              context.read<StrayViewModel>().fetchStrays(),
            ]);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeroWithCategoryCard(context, vm, isDonor, isNgo),
                const SizedBox(height: 48),
                _buildStrayRadarActionCard(context),
                if (!vm.isSignedIn) _buildSignInPrompt(vm),
                if (vm.isSignedIn &&
                    (vm.userRole.toLowerCase() == 'adopter' || isNgo))
                  LifestyleRecommendations(onOpenPet: vm.gotoDetail),
                _buildPetsListView(vm, context),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStrayRadarActionCard(BuildContext context) {
    final strayVm = context.watch<StrayViewModel>();
    final count = strayVm.activeCount;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: InkWell(
        onTap: () {
          locator<NavigationService>().pushNamed(Routes.strayRadar,
              data: null, args: TransitionType.slideRight);
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF3D1B00), Color(0xFFFF7700)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 6,
                offset: Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.radar_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Stray Rescue Radar',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.red.shade600,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$count Active',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Report strays, dispatch rescue triage & claim custody.',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.white,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroWithCategoryCard(
      BuildContext context, HomeViewModel vm, bool isDonor, bool isNgo) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        _banner(context, vm, isDonor, isNgo),
        Positioned(
          left: 20,
          right: 20,
          bottom: -38,
          child: _buildCategoryCard(vm),
        ),
      ],
    );
  }

  Widget _banner(
      BuildContext context, HomeViewModel vm, bool isDonor, bool isNgo) {
    const brown = Color(0xff532406);
    final topPadding = MediaQuery.of(context).padding.top;
    final bannerHeight =
        (vm.isSearching ? 370.0 : (isNgo ? 350.0 : 330.0)) + topPadding;

    return Container(
      height: bannerHeight,
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Color(0xfff6c85f),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
        child: Stack(
          children: [
            // Full-width edge-to-edge carousel
            Positioned.fill(
              child: CarouselSlider(
                options: CarouselOptions(
                  height: bannerHeight,
                  viewportFraction: 1.0,
                  autoPlay: true,
                  autoPlayInterval: const Duration(seconds: 4),
                  autoPlayAnimationDuration: const Duration(milliseconds: 800),
                  autoPlayCurve: Curves.fastOutSlowIn,
                  enlargeCenterPage: false,
                ),
                items: vm.imagePaths.map((path) {
                  return Image.asset(
                    path,
                    fit: BoxFit.cover,
                    alignment: Alignment.centerRight,
                    width: double.infinity,
                    height: bannerHeight,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  );
                }).toList(),
              ),
            ),

            // Foreground pinned inside SafeArea
            SafeArea(
              bottom: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final textBlockWidth =
                      (constraints.maxWidth * (isNgo ? 0.72 : 0.54))
                          .clamp(160.0, 420.0);
                  return Stack(
                    children: [
                      // Search bar if active
                      if (vm.isSearching)
                        Positioned(
                          left: 16,
                          right: 16,
                          top: 8,
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  autofocus: true,
                                  onChanged: vm.searchPets,
                                  decoration: const InputDecoration(
                                    filled: true,
                                    fillColor: Colors.white,
                                    hintText: 'Search pets by name...',
                                    prefixIcon:
                                        Icon(Icons.search, color: brown),
                                    contentPadding: EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 10),
                                    border: OutlineInputBorder(
                                      borderRadius:
                                          BorderRadius.all(Radius.circular(28)),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                onPressed: vm.toggleSearch,
                                tooltip: 'Close search',
                                icon: const Icon(Icons.close, color: brown),
                              ),
                            ],
                          ),
                        )
                      else
                        Positioned(
                          top: 8,
                          right: 8,
                          child: IconButton(
                            tooltip: 'Search pets',
                            onPressed: vm.toggleSearch,
                            icon: const Icon(Icons.search,
                                color: brown, size: 26),
                          ),
                        ),

                      // Left-aligned text block
                      Positioned(
                        left: 20,
                        top: vm.isSearching ? 66 : 18,
                        bottom: 20,
                        width: textBlockWidth,
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.topLeft,
                            child: SizedBox(
                              width: textBlockWidth,
                              child: isNgo
                                  ? Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.shield,
                                                color: brown, size: 20),
                                            SizedBox(width: 6),
                                            Text(
                                              'Verified Shelter',
                                              style: TextStyle(
                                                color: brown,
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        const Text(
                                          'Rescue, List\n& Adopt ❤️',
                                          style: TextStyle(
                                            color: brown,
                                            fontSize: 26,
                                            fontWeight: FontWeight.bold,
                                            height: 1.15,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        const Text(
                                          'Intake, Care & Community Adoptions',
                                          style: TextStyle(
                                            color: brown,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            height: 1.2,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            FilledButton.icon(
                                              style: FilledButton.styleFrom(
                                                backgroundColor:
                                                    const Color(0xff532406),
                                                foregroundColor: Colors.white,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 8),
                                                visualDensity:
                                                    VisualDensity.compact,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                              ),
                                              onPressed: () async {
                                                final result = await locator<
                                                        NavigationService>()
                                                    .pushNamed(
                                                  Routes.petpage,
                                                  data: null,
                                                  args:
                                                      TransitionType.slideRight,
                                                );
                                                if (result != true) {
                                                  await refreshDonorPetLists();
                                                  await vm.getPets();
                                                }
                                              },
                                              icon: const Icon(Icons.add,
                                                  size: 15),
                                              label: const Text(
                                                'List Shelter Pet',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ),
                                            OutlinedButton.icon(
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor: brown,
                                                side: const BorderSide(
                                                    color: brown, width: 1.2),
                                                backgroundColor: Colors.white
                                                    .withValues(alpha: 0.85),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 8),
                                                visualDensity:
                                                    VisualDensity.compact,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                              ),
                                              onPressed: () async {
                                                await vm.getPets();
                                                if (!vm.isSearching)
                                                  vm.toggleSearch();
                                                vm.viewAll(true);
                                              },
                                              icon: const Icon(Icons.search,
                                                  size: 15),
                                              label: const Text(
                                                'Browse & Adopt Pets',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ),
                                            FilledButton.icon(
                                              style: FilledButton.styleFrom(
                                                backgroundColor:
                                                    const Color(0xFFFF7700),
                                                foregroundColor: Colors.white,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 8),
                                                visualDensity:
                                                    VisualDensity.compact,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                              ),
                                              onPressed: () {
                                                locator<NavigationService>()
                                                    .pushNamed(
                                                  Routes.strayRadar,
                                                  data: null,
                                                  args:
                                                      TransitionType.slideRight,
                                                );
                                              },
                                              icon: const Icon(
                                                  Icons.radar_rounded,
                                                  size: 15),
                                              label: const Text(
                                                'Stray Rescue Radar',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    )
                                  : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.pets,
                                                color: brown, size: 20),
                                            const SizedBox(width: 6),
                                            Text(
                                              isDonor ? 'Donor' : 'Adopter',
                                              style: const TextStyle(
                                                color: brown,
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          isDonor
                                              ? 'Donate a\npet ❤️'
                                              : 'Adopt a\npet ❤️',
                                          style: const TextStyle(
                                            color: brown,
                                            fontSize: 30,
                                            fontWeight: FontWeight.bold,
                                            height: 1.15,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          isDonor
                                              ? 'Give a Pet a\nLoving Home'
                                              : 'Find Your New\nBest Friend',
                                          style: const TextStyle(
                                            color: brown,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w500,
                                            height: 1.2,
                                          ),
                                        ),
                                        const SizedBox(height: 14),
                                        FilledButton(
                                          style: FilledButton.styleFrom(
                                            backgroundColor:
                                                const Color(0xff532406),
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 22, vertical: 10),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(24),
                                            ),
                                          ),
                                          onPressed: vm.onActionPressed,
                                          child: Text(
                                            isDonor
                                                ? 'Donate Now !'
                                                : 'Adopt Now !',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryCard(HomeViewModel vm) {
    const categories = [
      {'name': 'Bird', 'type': 'bird'},
      {'name': 'Cat', 'type': 'cat'},
      {'name': 'Dog', 'type': 'dog'},
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: categories.map((cat) {
          final name = cat['name']!;
          final isSelected =
              vm.selectedAnimal.toLowerCase() == name.toLowerCase();
          return _buildCategoryItem(
            name: name,
            isSelected: isSelected,
            onTap: () => vm.filteredSelection(name),
            iconWidget: _buildCategoryIcon(vm, name),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCategoryIcon(HomeViewModel vm, String name) {
    const darkBrown = Color(0xFF5C3419);
    final assetPath = vm.getSvgs(name);

    return Image.asset(
      assetPath,
      width: 34,
      height: 34,
      color: darkBrown,
      colorBlendMode: BlendMode.srcIn,
      errorBuilder: (_, __, ___) => const Icon(
        Icons.pets,
        size: 34,
        color: darkBrown,
      ),
    );
  }

  Widget _buildCategoryItem({
    required String name,
    required bool isSelected,
    required VoidCallback onTap,
    required Widget iconWidget,
  }) {
    const darkBrown = Color(0xFF5C3419);
    const yellow = Color(0xfff6c85f);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? yellow : const Color(0xfffef8ec),
                border: Border.all(
                  color: isSelected ? darkBrown : const Color(0xffedd8ab),
                  width: isSelected ? 2 : 1.5,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: yellow.withValues(alpha: 0.5),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Center(child: iconWidget),
            ),
            const SizedBox(height: 6),
            Text(
              name,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: darkBrown,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignInPrompt(HomeViewModel vm) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sign in to find your new best friend',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text(
            'Create an adopter account or sign in to browse pets and get lifestyle suggestions.',
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: vm.onActionPressed,
            child: const Text('Sign in or create an account'),
          ),
        ],
      ),
    );
  }

  Widget _buildPetsListView(HomeViewModel vm, BuildContext context) {
    final isDonor = vm.userRole.toLowerCase() == 'donor';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                isDonor ? 'My Listed Pets' : 'Available Pets',
                style: const TextStyle(
                  color: Color(0xff3d1c06),
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: vm.isSignedIn ? vm.getPets : null,
                    tooltip: 'Refresh pets',
                    icon: const Icon(Icons.refresh),
                  ),
                  ChoiceChip(
                    label: const Text('View All'),
                    selected: vm.boolValue,
                    onSelected: vm.viewAll,
                  ),
                ],
              ),
            ],
          ),
          if (vm.petSelection.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final animal in vm.petSelection)
                    ChoiceChip(
                      label: Text(animal),
                      selected: vm.selectedAnimal == animal,
                      onSelected: (_) => vm.filteredSelection(animal),
                    ),
                ],
              ),
            ),
          petsListView(vm),
        ],
      ),
    );
  }

  Widget petsListView(HomeViewModel viewModel) {
    final pets = viewModel.filteredPets;
    final isDonor = viewModel.userRole.toLowerCase() == 'donor';
    final currentUserId = locator<GlobalService>().getuser()?.userId;

    if (pets == null) {
      return const Padding(
          padding: EdgeInsets.all(24), child: CircularProgressIndicator());
    }
    if (pets.isEmpty) {
      if (isDonor) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.pets, size: 56, color: Color(0xff8d6e63)),
                const SizedBox(height: 12),
                const Text(
                  'No pets listed yet',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xff3d1c06),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'List a pet to help them find a loving and caring home.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: Colors.black54),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xff532406),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                  ),
                  onPressed: viewModel.onActionPressed,
                  icon: const Icon(Icons.add),
                  label: const Text('Donate Now !',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        );
      }
      return const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Text(
              'No available pets yet. Approved, published pets will appear here. Refresh to check for new listings.'));
    }
    return LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth >= 900
          ? 4
          : constraints.maxWidth >= 600
              ? 3
              : constraints.maxWidth >= 360
                  ? 2
                  : 1;
      final cardWidth = (constraints.maxWidth - (columns - 1) * 12) / columns;
      return Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 32),
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final pet in pets)
              SizedBox(
                width: cardWidth,
                child: Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => viewModel.gotoDetail(pet),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          children: [
                            AppNetworkImage(
                              imageUrl: pet.image ?? '',
                              height: 140,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => const SizedBox(
                                height: 140,
                                child: Center(
                                  child: Icon(Icons.pets,
                                      size: 44, color: Color(0xff8d6e63)),
                                ),
                              ),
                            ),
                            if (currentUserId != null &&
                                pet.donorId == currentUserId)
                              const Positioned(
                                top: 6,
                                left: 6,
                                child: YourListingBadge(compact: true),
                              ),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pet.name ?? 'Pet',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xff3d1c06),
                                ),
                              ),
                              if (pet.isShelterListing == true) ...[
                                const SizedBox(height: 4),
                                VerifiedShelterBadge(
                                  shelterName: pet.shelterName,
                                  compact: true,
                                ),
                              ],
                              if (isDonor) ...[
                                const SizedBox(height: 4),
                                Builder(builder: (context) {
                                  final isApproved = pet.isApprovedClean;
                                  final isRejected = pet.isRejectedClean;
                                  final isLive = pet.isLive ?? false;
                                  final isAdopted = pet.isAdoptedClean;

                                  final statusColor = isApproved
                                      ? Colors.green
                                      : (isRejected
                                          ? Colors.red
                                          : Colors.orange);

                                  final String liveBadgeText;
                                  final Color liveBadgeColor;
                                  if (isAdopted) {
                                    liveBadgeText = 'Adopted';
                                    liveBadgeColor = Colors.purple;
                                  } else if (isApproved) {
                                    liveBadgeText =
                                        isLive ? 'Live' : 'Not published';
                                    liveBadgeColor =
                                        isLive ? Colors.green : Colors.blueGrey;
                                  } else if (isRejected) {
                                    liveBadgeText = 'Needs changes';
                                    liveBadgeColor = Colors.red;
                                  } else {
                                    liveBadgeText = 'Awaiting approval';
                                    liveBadgeColor = Colors.orange;
                                  }

                                  return Wrap(
                                    spacing: 4,
                                    runSpacing: 4,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: statusColor.withValues(
                                              alpha: 0.15),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                              color: statusColor.withValues(
                                                  alpha: 0.6)),
                                        ),
                                        child: Text(
                                          isApproved
                                              ? 'Approved'
                                              : (isRejected
                                                  ? 'Rejected'
                                                  : 'Pending'),
                                          style: TextStyle(
                                            color: statusColor,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: liveBadgeColor.withValues(
                                              alpha: 0.15),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: liveBadgeColor.withValues(
                                                alpha: 0.6),
                                          ),
                                        ),
                                        child: Text(
                                          liveBadgeText,
                                          style: TextStyle(
                                            color: liveBadgeColor ==
                                                    Colors.green
                                                ? Colors.green.shade800
                                                : (liveBadgeColor ==
                                                        Colors.orange
                                                    ? Colors.orange.shade900
                                                    : (liveBadgeColor ==
                                                            Colors.purple
                                                        ? Colors.purple.shade800
                                                        : (liveBadgeColor ==
                                                                Colors.red
                                                            ? Colors
                                                                .red.shade800
                                                            : Colors.blueGrey
                                                                .shade800))),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 10,
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                              ],
                              const SizedBox(height: 2),
                              Text(
                                pet.breed ?? 'Breed unconfirmed',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${pet.age ?? 0} years old',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Owner: ${pet.ownerName ?? "Pet owner"}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  const Icon(Icons.location_on,
                                      size: 12, color: Colors.black38),
                                  const SizedBox(width: 2),
                                  Expanded(
                                    child: Text(
                                      (pet.locationLabel?.trim().isNotEmpty ==
                                              true
                                          ? pet.locationLabel!
                                          : (pet.location?.trim().isNotEmpty ==
                                                  true
                                              ? pet.location!
                                              : 'Location not provided')),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.black45,
                                      ),
                                    ),
                                  ),
                                  if (pet.distanceKm != null) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 5, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFF7700)
                                            .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '${pet.distanceKm!.toStringAsFixed(1)} km away',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFFD35400),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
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
    });
  }
}
