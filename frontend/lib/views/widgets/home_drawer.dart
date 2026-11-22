import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/home_view_model.dart';
import 'package:petadoption/viewModel/profile_view_model.dart';
import 'package:petadoption/views/widgets/meetups_bottom_sheets.dart';

class HomeDrawer extends StatelessWidget {
  const HomeDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    const espressoBrown = Color(0xFF532406);
    const darkBrown = Color(0xFF3E2723);
    const amberAccent = Color(0xFFFF9B04);
    const creamBg = Color(0xFFFAF3E0);

    final globalService = locator<GlobalService>();
    final user = globalService.getuser();
    final profileViewModel = context.watch<ProfileViewModel>();
    final homeViewModel = context.watch<HomeViewModel>();
    final profile = profileViewModel.userProfile;

    // Role checks
    final roleLower = (globalService.activeRole.isNotEmpty
            ? globalService.activeRole
            : (user?.role ?? homeViewModel.userRole))
        .toLowerCase();
    final isAdmin = roleLower == 'admin';
    final isNgo = !isAdmin &&
        (roleLower == 'ngo' ||
            (user?.isNgo == true) ||
            (user?.orgName != null && user!.orgName!.trim().isNotEmpty));
    final isDonor = !isAdmin && !isNgo && roleLower == 'donor';
    final isAdopter = !isAdmin && !isNgo && !isDonor;

    final String roleBadgeText;
    if (isAdmin) {
      roleBadgeText = 'Admin';
    } else if (isNgo) {
      roleBadgeText = 'Verified NGO';
    } else if (isDonor) {
      roleBadgeText = 'Donor';
    } else {
      roleBadgeText = 'Adopter';
    }

    final String displayName = (profile?.name.trim().isNotEmpty == true)
        ? profile!.name
        : ((user?.name?.trim().isNotEmpty == true)
            ? user!.name!
            : (homeViewModel.isSignedIn ? "Pet Match User" : "Guest"));
    final String displayEmail =
        user?.email ?? (homeViewModel.isSignedIn ? "" : "Sign in to access workflows");

    return Drawer(
      backgroundColor: creamBg,
      child: Column(
        children: [
          // Drawer Header with Name, Email, and Role
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 20, 16, 20),
            decoration: const BoxDecoration(
              color: espressoBrown,
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: creamBg,
                        backgroundImage: (user?.profileImage != null &&
                                user!.profileImage!.isNotEmpty)
                            ? NetworkImage(user.profileImage!)
                            : null,
                        child: (user?.profileImage == null ||
                                user!.profileImage!.isEmpty)
                            ? const Icon(Icons.person,
                                color: espressoBrown, size: 32)
                            : null,
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        tooltip: 'Close menu',
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (displayEmail.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      displayEmail,
                      style: const TextStyle(
                        color: Color(0xFFF0E5D8),
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: amberAccent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (roleBadgeText == 'Verified NGO') ...[
                          const Icon(Icons.verified,
                              size: 13, color: espressoBrown),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          roleBadgeText,
                          style: const TextStyle(
                            color: espressoBrown,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Role-relevant workflows list
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                // 1. My Adoptions (Adopter only)
                if (isAdopter)
                  ListTile(
                    leading: const Icon(Icons.pets, color: espressoBrown),
                    title: const Text(
                      'My Adoptions',
                      style: TextStyle(
                          color: darkBrown, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text('Active applications & adopted pets'),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded,
                        size: 14, color: darkBrown),
                    onTap: () {
                      Navigator.pop(context);
                      locator<NavigationService>().pushNamed(
                        Routes.myAdoptions,
                        data: null,
                        args: TransitionType.slideRight,
                      );
                    },
                  ),

                // 2. Post-Adoption Check-Ins (Adopter only)
                if (isAdopter)
                  ListTile(
                    leading: const Icon(Icons.health_and_safety_outlined,
                        color: espressoBrown),
                    title: const Text(
                      'Post-Adoption Check-Ins',
                      style: TextStyle(
                          color: darkBrown, fontWeight: FontWeight.w600),
                    ),
                    subtitle:
                        const Text('Welfare milestone logs & health checks'),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded,
                        size: 14, color: darkBrown),
                    onTap: () {
                      Navigator.pop(context);
                      locator<NavigationService>().pushNamed(
                        Routes.postAdoptionCheckups,
                        data: null,
                        args: TransitionType.slideRight,
                      );
                    },
                  ),

                // 3. Listed Pets / Shelter Pets (Donor & NGO)
                if (isDonor || isNgo)
                  ListTile(
                    leading: const Icon(Icons.format_list_bulleted_rounded,
                        color: espressoBrown),
                    title: Text(
                      isNgo ? 'Shelter Pets' : 'My Listed Pets',
                      style: const TextStyle(
                          color: darkBrown, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      isNgo
                          ? 'Manage shelter listings & adopted pets'
                          : 'Manage listings & approval status',
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded,
                        size: 14, color: darkBrown),
                    onTap: () {
                      Navigator.pop(context);
                      locator<NavigationService>().pushNamed(
                        Routes.myPetsPage,
                        data: null,
                        args: TransitionType.slideRight,
                      );
                    },
                  ),

                // 4. Add Pet / List Shelter Pet (Donor & NGO)
                if (isDonor || isNgo)
                  ListTile(
                    leading: const Icon(Icons.add_circle_outline_rounded,
                        color: espressoBrown),
                    title: Text(
                      isNgo ? 'List Shelter Pet' : 'Donate / Add Pet',
                      style: const TextStyle(
                          color: darkBrown, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      isNgo
                          ? 'Add a rescued or shelter pet for adoption'
                          : 'List a pet for adoption',
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded,
                        size: 14, color: darkBrown),
                    onTap: () {
                      Navigator.pop(context);
                      locator<NavigationService>().pushNamed(
                        Routes.petpage,
                        data: null,
                        args: TransitionType.slideRight,
                      );
                    },
                  ),

                // 5. Post-Adoption Welfare Monitor (Donor, NGO, Admin)
                if (isDonor || isNgo || isAdmin)
                  ListTile(
                    leading: const Icon(Icons.monitor_heart_outlined,
                        color: espressoBrown),
                    title: const Text(
                      'Post-Adoption Welfare Monitor',
                      style: TextStyle(
                          color: darkBrown, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      isNgo
                          ? 'Monitor welfare check-ins for adopted shelter pets'
                          : 'Review adopter welfare check-ins',
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios_rounded,
                        size: 14, color: darkBrown),
                    onTap: () {
                      Navigator.pop(context);
                      locator<NavigationService>().pushNamed(
                        Routes.welfareMonitor,
                        data: null,
                        args: TransitionType.slideRight,
                      );
                    },
                  ),

                // 6. Meetups & Handover Schedule (All roles)
                ListTile(
                  leading:
                      const Icon(Icons.handshake_outlined, color: espressoBrown),
                  title: const Text(
                    'Meetups & Handover Schedule',
                    style: TextStyle(
                        color: darkBrown, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Handover meetings & logistics'),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded,
                      size: 14, color: darkBrown),
                  onTap: () {
                    Navigator.pop(context);
                    showMeetupsModalSheet(context, profileViewModel);
                  },
                ),

                // 7. Secure Meetup (All roles)
                ListTile(
                  leading: const Icon(Icons.lock_outline_rounded,
                      color: espressoBrown),
                  title: const Text(
                    'Secure Meetup',
                    style: TextStyle(
                        color: darkBrown, fontWeight: FontWeight.w600),
                  ),
                  subtitle:
                      const Text('Safe handoff verification & check-ins'),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded,
                      size: 14, color: darkBrown),
                  onTap: () {
                    Navigator.pop(context);
                    showSecureMeetupsModalSheet(context, profileViewModel);
                  },
                ),

                // 8. Payment Requests (All roles)
                ListTile(
                  leading: const Icon(Icons.payments_outlined,
                      color: espressoBrown),
                  title: const Text(
                    'Payment Requests',
                    style: TextStyle(
                        color: darkBrown, fontWeight: FontWeight.w600),
                  ),
                  subtitle:
                      const Text('Review adoption fee requests & transfers'),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded,
                      size: 14, color: darkBrown),
                  onTap: () {
                    Navigator.pop(context);
                    locator<NavigationService>().pushNamed(
                      Routes.transferPayments,
                      data: null,
                      args: TransitionType.slideRight,
                    );
                  },
                ),

                // 9. Stray Rescue Radar (All roles)
                ListTile(
                  leading:
                      const Icon(Icons.radar_rounded, color: espressoBrown),
                  title: const Text(
                    'Stray Rescue Radar',
                    style: TextStyle(
                        color: darkBrown, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Community stray alerts & map view'),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded,
                      size: 14, color: darkBrown),
                  onTap: () {
                    Navigator.pop(context);
                    locator<NavigationService>().pushNamed(
                      Routes.strayRadar,
                      data: null,
                      args: TransitionType.slideRight,
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
