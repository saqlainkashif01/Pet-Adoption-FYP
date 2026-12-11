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
      width: (MediaQuery.of(context).size.width * 0.72).clamp(240.0, 290.0),
      backgroundColor: creamBg,
      child: Column(
        children: [
          // Drawer Header with Name, Email, and Role
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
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
                        radius: 26,
                        backgroundColor: creamBg,
                        backgroundImage: (user?.profileImage != null &&
                                user!.profileImage!.isNotEmpty)
                            ? NetworkImage(user.profileImage!)
                            : null,
                        child: (user?.profileImage == null ||
                                user!.profileImage!.isEmpty)
                            ? const Icon(Icons.person,
                                color: espressoBrown, size: 28)
                            : null,
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white, size: 22),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        tooltip: 'Close menu',
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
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
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: amberAccent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (roleBadgeText == 'Verified NGO') ...[
                          const Icon(Icons.verified,
                              size: 12, color: espressoBrown),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          roleBadgeText,
                          style: const TextStyle(
                            color: espressoBrown,
                            fontWeight: FontWeight.bold,
                            fontSize: 10.5,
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
              padding: const EdgeInsets.symmetric(vertical: 4),
              children: [
                // 1. My Adoptions (Adopter only)
                if (isAdopter)
                  _buildDrawerOption(
                    context: context,
                    icon: Icons.pets,
                    title: 'My Adoptions',
                    subtitle: 'Active applications & adopted pets',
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
                  _buildDrawerOption(
                    context: context,
                    icon: Icons.health_and_safety_outlined,
                    title: 'Post-Adoption Check-Ins',
                    subtitle: 'Welfare milestone logs & health checks',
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
                  _buildDrawerOption(
                    context: context,
                    icon: Icons.format_list_bulleted_rounded,
                    title: isNgo ? 'Shelter Pets' : 'My Listed Pets',
                    subtitle: isNgo
                        ? 'Manage shelter listings & adopted pets'
                        : 'Manage listings & approval status',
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
                  _buildDrawerOption(
                    context: context,
                    icon: Icons.add_circle_outline_rounded,
                    title: isNgo ? 'List Shelter Pet' : 'Donate / Add Pet',
                    subtitle: isNgo
                        ? 'Add a rescued or shelter pet for adoption'
                        : 'List a pet for adoption',
                    onTap: () {
                      Navigator.pop(context);
                      locator<NavigationService>().pushNamed(
                        Routes.petpage,
                        data: null,
                        args: TransitionType.slideRight,
                      );
                    },
                  ),

                // 4b. Previously Donated Pets / Return Requests (Donor & NGO)
                if (isDonor || isNgo)
                  _buildDrawerOption(
                    context: context,
                    icon: Icons.assignment_return_outlined,
                    title: 'Previously Donated Pets / Return Requests',
                    subtitle: 'Adoption history & active return/rehoming requests',
                    onTap: () {
                      Navigator.pop(context);
                      locator<NavigationService>().pushNamed(
                        Routes.previouslyDonatedPets,
                        data: null,
                        args: TransitionType.slideRight,
                      );
                    },
                  ),

                // 5. Post-Adoption Welfare Monitor (Donor, NGO, Admin)
                if (isDonor || isNgo || isAdmin)
                  _buildDrawerOption(
                    context: context,
                    icon: Icons.monitor_heart_outlined,
                    title: 'Post-Adoption Welfare Monitor',
                    subtitle: isNgo
                        ? 'Monitor welfare check-ins for adopted shelter pets'
                        : 'Review adopter welfare check-ins',
                    onTap: () {
                      Navigator.pop(context);
                      locator<NavigationService>().pushNamed(
                        Routes.welfareMonitor,
                        data: null,
                        args: TransitionType.slideRight,
                      );
                    },
                  ),

                // 5b. Pet Return & Rehoming Requests (Admin only)
                if (isAdmin)
                  _buildDrawerOption(
                    context: context,
                    icon: Icons.assignment_return_outlined,
                    title: 'Pet Return & Rehoming Requests',
                    subtitle: 'Review return appeals & approve rehomings',
                    onTap: () {
                      Navigator.pop(context);
                      locator<NavigationService>().pushNamed(
                        Routes.petReturnAdmin,
                        data: null,
                        args: TransitionType.slideRight,
                      );
                    },
                  ),

                // 6. Adoption Pipeline (Adopter, Donor, NGO)
                if (isAdopter || isDonor || isNgo)
                  _buildDrawerOption(
                    context: context,
                    icon: Icons.assignment_turned_in_outlined,
                    title: 'Adoption Pipeline',
                    subtitle: 'Applications, Meetups & Handover',
                    onTap: () {
                      Navigator.pop(context);
                      locator<NavigationService>().pushNamed(
                        Routes.adoptionPipeline,
                        data: {
                          'initialTab': (isAdopter && !isNgo) ? 1 : 0,
                        },
                        args: TransitionType.slideRight,
                      );
                    },
                  ),

                // 7. Secure Meetup (All roles)
                _buildDrawerOption(
                  context: context,
                  icon: Icons.lock_outline_rounded,
                  title: 'Secure Meetup',
                  subtitle: 'Safe handoff verification & check-ins',
                  onTap: () {
                    Navigator.pop(context);
                    showSecureMeetupsModalSheet(context, profileViewModel);
                  },
                ),

                // 8. Payment Requests (All roles)
                _buildDrawerOption(
                  context: context,
                  icon: Icons.payments_outlined,
                  title: 'Payment Requests',
                  subtitle: 'Review adoption fee requests & transfers',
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
                _buildDrawerOption(
                  context: context,
                  icon: Icons.radar_rounded,
                  title: 'Stray Rescue Radar',
                  subtitle: 'Community stray alerts & map view',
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

  Widget _buildDrawerOption({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    const espressoBrown = Color(0xFF532406);
    const darkBrown = Color(0xFF3E2723);

    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14.0, vertical: 6.0),
      horizontalTitleGap: 12.0,
      leading: Icon(icon, color: espressoBrown, size: 20.0),
      title: Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: darkBrown,
          fontWeight: FontWeight.w600,
          fontSize: 14.0,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 11.5,
          height: 1.25,
        ),
      ),
      trailing: const Icon(
        Icons.arrow_forward_ios_rounded,
        size: 16.0,
        color: darkBrown,
      ),
      onTap: onTap,
    );
  }
}
