import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/delete_pet_dialog.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:petadoption/custom_widgets/adoption_fee_section.dart';
import 'package:petadoption/custom_widgets/special_needs_section.dart';
import 'package:petadoption/custom_widgets/mode_switch_prompt.dart';
import 'package:petadoption/custom_widgets/lifestyle_recommendations.dart';
import 'package:petadoption/custom_widgets/stateful_wrapper.dart';
import 'package:petadoption/helpers/api_error_helper.dart';
import 'package:petadoption/helpers/current_location.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/helpers/pet_age_formatter.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/home_view_model.dart';
import 'package:petadoption/viewModel/profile_view_model.dart';
import 'package:petadoption/viewModel/stray_view_model.dart';
import 'package:petadoption/viewModel/notification_view_model.dart';
import 'package:petadoption/views/widgets/home_drawer.dart';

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
        context.read<NotificationViewModel>().fetchNotifications(silent: true);
        if (vm.isSignedIn) {
          context.read<ProfileViewModel>().getUser();
        }
      },
      onDispose: () {},
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
        child: Scaffold(
          drawer: const HomeDrawer(),
          backgroundColor: Colors.white,
          body: RefreshIndicator(
            onRefresh: () async {
              await Future.wait([
                vm.getPets(),
                context.read<StrayViewModel>().fetchStrays(),
                context
                    .read<NotificationViewModel>()
                    .fetchNotifications(silent: true),
                if (vm.isSignedIn) context.read<ProfileViewModel>().getUser(),
              ]);
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 110),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeroWithCategoryCard(context, vm, isDonor, isNgo),
                  const SizedBox(height: 48),
                  if (!isNgo) _buildStrayRadarActionCard(context),
                  if (!vm.isSignedIn) _buildSignInPrompt(vm),
                  if (vm.isSignedIn &&
                      vm.userRole.toLowerCase() == 'adopter' &&
                      !isNgo)
                    LifestyleRecommendations(onOpenPet: vm.gotoDetail),
                  _buildPetsListView(vm, context),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStrayRadarActionCard(BuildContext context) {
    final strayVm = context.watch<StrayViewModel>();
    final homeVm = context.read<HomeViewModel>();
    final role = homeVm.userRole.trim().toLowerCase();
    final isPrivileged = role == 'ngo' || role == 'admin';
    final count = strayVm.activeCount;
    final myCount = strayVm.reports.length;
    final badgeText = isPrivileged
        ? '$count Active'
        : (myCount > 0 ? '$myCount My Reports' : 'Report Stray');
    final subtitleText = isPrivileged
        ? 'Report strays, dispatch rescue triage & claim custody.'
        : 'Report a stray & track your reported rescue status';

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
                            badgeText,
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
                    Text(
                      subtitleText,
                      style: const TextStyle(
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

  Widget _buildNotificationBell(BuildContext context, HomeViewModel vm) {
    if (!vm.isSignedIn) return const SizedBox.shrink();

    final notifVm = context.watch<NotificationViewModel>();
    final count = notifVm.unreadCount;
    const brown = Color(0xff532406);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'Notification Center',
          icon: const Icon(Icons.notifications_outlined, color: brown, size: 26),
          onPressed: () async {
            await locator<NavigationService>().pushNamed(
              Routes.notifications,
              data: null,
              args: TransitionType.slideRight,
            );
            if (context.mounted) {
              context.read<NotificationViewModel>().fetchNotifications(silent: true);
            }
          },
        ),
        if (count > 0)
          Positioned(
            top: 6,
            right: 6,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                decoration: BoxDecoration(
                  color: const Color(0xFFD32F2F),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1.5),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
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
    final mediaQuery = MediaQuery.of(context);
    final topPadding = mediaQuery.padding.top;
    final screenWidth = mediaQuery.size.width;
    final isMobile = screenWidth < 600;
    final bannerHeight = (isMobile
            ? (vm.isSearching ? 320.0 : 300.0)
            : (vm.isSearching ? 370.0 : 330.0)) +
        topPadding;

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
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final textBlockWidth = isMobile
                  ? screenWidth * 0.46
                  : (constraints.maxWidth * 0.46).clamp(220.0, 440.0);
              final imageWidth = isMobile
                  ? screenWidth * 0.56
                  : (constraints.maxWidth * 0.48).clamp(240.0, 560.0);
              final heroTopOffset = vm.isSearching ? 64.0 : 56.0;

              final heroImageWidth =
                  isMobile ? screenWidth * 0.58 : imageWidth;
              final heroImageHeight =
                  isMobile ? 255.0 : (constraints.maxHeight - heroTopOffset);

              return Stack(
                children: [
                  // Right-anchored hero pet cutout carousel (above yellow bg, behind text & category card)
                  Positioned(
                    right: isMobile ? -10 : 0,
                    bottom: 0,
                    child: SizedBox(
                      width: heroImageWidth,
                      height: heroImageHeight,
                      child: CarouselSlider(
                        options: CarouselOptions(
                          height: heroImageHeight,
                          viewportFraction: 1.0,
                          autoPlay: true,
                          autoPlayInterval: const Duration(seconds: 4),
                          autoPlayAnimationDuration:
                              const Duration(milliseconds: 800),
                          autoPlayCurve: Curves.fastOutSlowIn,
                          enlargeCenterPage: false,
                        ),
                        items: vm.imagePaths.map((path) {
                          // Carousel PNGs are 1536x1024 landscape canvases with the
                          // pet only in the right half. Scale by height (not contain,
                          // which is width-capped and made the pet tiny) and let the
                          // transparent left half be clipped by the carousel viewport.
                          return SizedBox(
                            width: heroImageWidth,
                            height: heroImageHeight,
                            child: Image.asset(
                              path,
                              fit: BoxFit.fitHeight,
                              alignment: Alignment.bottomRight,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox.shrink(),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),

                  // Left-aligned text & CTA column (above pet image as safety net)
                  Positioned(
                    left: isMobile ? 16 : 24,
                    top: heroTopOffset,
                    bottom: 52,
                    width: textBlockWidth,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: textBlockWidth,
                          child: isNgo
                              ? _buildNgoHeroContent(vm, brown, isMobile)
                              : _buildUserHeroContent(
                                  vm, brown, isDonor, isMobile),
                        ),
                      ),
                    ),
                  ),

                  // Top navigation row (Menu, Search, Bell) or Search Bar
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: vm.isSearching
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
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
                                        borderRadius: BorderRadius.all(
                                            Radius.circular(28)),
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
                        : Padding(
                            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Builder(
                                      builder: (scaffoldContext) => IconButton(
                                        tooltip: 'Open menu',
                                        constraints: const BoxConstraints(
                                            minWidth: 44, minHeight: 44),
                                        padding: const EdgeInsets.all(8),
                                        icon: const Icon(Icons.menu,
                                            color: brown, size: 26),
                                        onPressed: () {
                                          Scaffold.of(scaffoldContext)
                                              .openDrawer();
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      tooltip: 'Search pets',
                                      constraints: const BoxConstraints(
                                          minWidth: 44, minHeight: 44),
                                      padding: const EdgeInsets.all(8),
                                      onPressed: vm.toggleSearch,
                                      icon: const Icon(Icons.search,
                                          color: brown, size: 24),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _buildNotificationBell(context, vm),
                                  ],
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildNgoHeroContent(HomeViewModel vm, Color brown, bool isMobile) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shield, color: brown, size: isMobile ? 16 : 18),
            const SizedBox(width: 6),
            Text(
              'Verified Shelter',
              style: TextStyle(
                color: brown,
                fontSize: isMobile ? 12.5 : 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Rescue, List & Adopt ❤️',
          maxLines: 2,
          style: TextStyle(
            color: brown,
            fontSize: isMobile ? 22 : 26,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Intake, Care & Community Adoptions',
          maxLines: 2,
          style: TextStyle(
            color: brown,
            fontSize: isMobile ? 12 : 14,
            fontWeight: FontWeight.w500,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: brown,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            visualDensity: VisualDensity.compact,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            elevation: 2,
          ),
          onPressed: () async {
            final result = await locator<NavigationService>().pushNamed(
              Routes.petpage,
              data: null,
              args: TransitionType.slideRight,
            );
            if (result != true) {
              await refreshDonorPetLists();
              await vm.getPets();
            }
          },
          icon: const Icon(Icons.add, size: 16),
          label: const Text(
            'List Shelter Pet',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUserHeroContent(
      HomeViewModel vm, Color brown, bool isDonor, bool isMobile) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.pets, color: brown, size: isMobile ? 16 : 18),
            const SizedBox(width: 6),
            Text(
              isDonor ? 'Donor' : 'Adopter',
              style: TextStyle(
                color: brown,
                fontSize: isMobile ? 12.5 : 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          isDonor ? 'Donate a pet ❤️' : 'Adopt a pet ❤️',
          maxLines: 2,
          style: TextStyle(
            color: brown,
            fontSize: isMobile ? 22.5 : 30,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isDonor ? 'Give a Pet a Loving Home' : 'Find Your New Best Friend',
          maxLines: 2,
          style: TextStyle(
            color: brown,
            fontSize: isMobile ? 12 : 15,
            fontWeight: FontWeight.w500,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: brown,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          onPressed: vm.onActionPressed,
          child: Text(
            isDonor ? 'Donate Now !' : 'Adopt Now !',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ],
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
    const espresso = Color(0xFF4A2C18);
    final assetPath = vm.getSvgs(name);

    return Image.asset(
      assetPath,
      width: 34,
      height: 34,
      color: espresso,
      colorBlendMode: BlendMode.srcIn,
      errorBuilder: (_, __, ___) => const Icon(
        Icons.pets,
        size: 34,
        color: espresso,
      ),
    );
  }

  Widget _buildCategoryItem({
    required String name,
    required bool isSelected,
    required VoidCallback onTap,
    required Widget iconWidget,
  }) {
    const espresso = Color(0xFF4A2C18);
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
                  color: isSelected ? espresso : const Color(0xFFD8C7B4),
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
                color: espresso,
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
          Row(
            children: [
              Expanded(
                child: Text(
                  isDonor ? 'My Listed Pets' : 'Available Pets',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xff3d1c06),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: vm.isSignedIn ? vm.getPets : null,
                tooltip: 'Refresh pets',
                iconSize: 20,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: const EdgeInsets.all(6),
                icon: const Icon(Icons.refresh,
                    size: 20, color: Color(0xff3d1c06)),
              ),
              const SizedBox(width: 4),
              ChoiceChip(
                label: const Text(
                  'View All',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                labelPadding: EdgeInsets.zero,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                selected: vm.boolValue,
                onSelected: vm.viewAll,
              ),
            ],
          ),
          if (vm.availableBreeds.isNotEmpty || (vm.pets?.isNotEmpty ?? false))
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 6),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('All Breeds'),
                      selected: vm.selectedBreed.isEmpty && !vm.freeOnly,
                      onSelected: (_) {
                        if (vm.freeOnly) vm.toggleFreeOnly();
                        vm.filterByBreed('');
                      },
                      selectedColor: const Color(0xfff6c85f),
                      backgroundColor: const Color(0xfffef8ec),
                      labelStyle: TextStyle(
                        color: vm.selectedBreed.isEmpty && !vm.freeOnly
                            ? const Color(0xFF3D1B00)
                            : const Color(0xFF5C3419),
                        fontWeight: vm.selectedBreed.isEmpty && !vm.freeOnly
                            ? FontWeight.bold
                            : FontWeight.w500,
                        fontSize: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: vm.selectedBreed.isEmpty && !vm.freeOnly
                              ? const Color(0xFF5C3419)
                              : const Color(0xffedd8ab),
                          width: vm.selectedBreed.isEmpty && !vm.freeOnly
                              ? 1.5
                              : 1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      avatar: Icon(
                        Icons.volunteer_activism,
                        size: 15,
                        color: vm.freeOnly
                            ? const Color(0xFF2E7D32)
                            : const Color(0xFF5C3419),
                      ),
                      label: const Text('Free Only'),
                      selected: vm.freeOnly,
                      onSelected: (_) => vm.toggleFreeOnly(),
                      selectedColor: const Color(0xFFE8F5E9),
                      backgroundColor: const Color(0xfffef8ec),
                      labelStyle: TextStyle(
                        color: vm.freeOnly
                            ? const Color(0xFF2E7D32)
                            : const Color(0xFF5C3419),
                        fontWeight:
                            vm.freeOnly ? FontWeight.bold : FontWeight.w500,
                        fontSize: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: vm.freeOnly
                              ? const Color(0xFF2E7D32)
                              : const Color(0xffedd8ab),
                          width: vm.freeOnly ? 1.5 : 1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    for (final breed in vm.availableBreeds) ...[
                      ChoiceChip(
                        label: Text(breed),
                        selected: vm.selectedBreed.toLowerCase() ==
                            breed.toLowerCase(),
                        onSelected: (_) => vm.filterByBreed(breed),
                        selectedColor: const Color(0xfff6c85f),
                        backgroundColor: const Color(0xfffef8ec),
                        labelStyle: TextStyle(
                          color: vm.selectedBreed.toLowerCase() ==
                                  breed.toLowerCase()
                              ? const Color(0xFF3D1B00)
                              : const Color(0xFF5C3419),
                          fontWeight: vm.selectedBreed.toLowerCase() ==
                                  breed.toLowerCase()
                              ? FontWeight.bold
                              : FontWeight.w500,
                          fontSize: 13,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(
                            color: vm.selectedBreed.toLowerCase() ==
                                    breed.toLowerCase()
                                ? const Color(0xFF5C3419)
                                : const Color(0xffedd8ab),
                            width: vm.selectedBreed.toLowerCase() ==
                                    breed.toLowerCase()
                                ? 1.5
                                : 1,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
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
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CupertinoActivityIndicator(
            radius: 16,
            color: Color(0xFF3E2723),
          ),
        ),
      );
    }
    if (pets.isEmpty) {
      if (isDonor) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.pets, size: 40, color: Color(0xff8d6e63)),
                const SizedBox(height: 8),
                const Text(
                  'No pets listed yet',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xff3d1c06),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'List a pet to help them find a loving and caring home.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xff532406),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 42),
                    fixedSize: const Size.fromHeight(42),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 0),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20)),
                  ),
                  onPressed: viewModel.onActionPressed,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Donate Now !',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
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
                            if (currentUserId != null &&
                                (pet.donorId == currentUserId ||
                                    pet.ownerId == currentUserId) &&
                                !pet.isAdoptedClean &&
                                (pet.status ?? '').trim().toLowerCase() !=
                                    'adopted')
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Material(
                                  color: const Color(0xFF3D1B00),
                                  shape: const CircleBorder(),
                                  elevation: 1.5,
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => confirmAndDeletePetListing(
                                        context, pet),
                                    child: const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                        color: Color(0xFFFAF6F0),
                                      ),
                                    ),
                                  ),
                                ),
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
                                PetAgeFormatter.format(pet),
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
                                  Builder(builder: (context) {
                                    final isSelfListing = currentUserId != null &&
                                        pet.donorId == currentUserId;
                                    final distanceKm = isSelfListing
                                        ? null
                                        : locator<CurrentLocation>()
                                            .distanceToPet(pet);
                                    if (distanceKm == null) {
                                      return const SizedBox.shrink();
                                    }
                                    return Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const SizedBox(width: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 5, vertical: 1.5),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFF7700)
                                                .withValues(alpha: 0.15),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            '${distanceKm.toStringAsFixed(1)} km away',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFFD35400),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  }),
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
