import '../custom_widgets/mode_switch_prompt.dart';
import 'package:circle_nav_bar/circle_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/viewModel/home_view_model.dart';
import 'package:petadoption/viewModel/message_view_model.dart';
import 'package:petadoption/viewModel/notification_view_model.dart';
import 'package:petadoption/views/message_info.dart';
import 'package:petadoption/views/profile_page.dart';
import 'package:petadoption/views/home_page.dart';
import 'package:provider/provider.dart';
import 'favourite_page.dart';
import 'my_adopted_pets_view.dart';
import 'my_pets_page.dart';
import 'search_page.dart';
import 'stray/stray_radar_screen.dart';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  late final PageController pageController;
  @override
  void initState() {
    super.initState();
    pageController =
        PageController(initialPage: context.read<HomeViewModel>().tabIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<MessageViewModel>().getMessagesInfo();
        context.read<NotificationViewModel>().fetchNotifications(silent: true);
      }
    });
  }

  @override
  void dispose() {
    pageController.dispose();
    super.dispose();
  }

  void goHome() {
    context.read<HomeViewModel>().tabIndex = 2;
    pageController.jumpToPage(2);
  }

  @override
  Widget build(BuildContext context) {
    HomeViewModel viewModel = context.watch<HomeViewModel>();
    final isDonor = viewModel.isDonor;
    final isNgo = viewModel.isNgo;

    return Scaffold(
      key: scaffoldKey,
      appBar: null,
      resizeToAvoidBottomInset: false,
      backgroundColor: const Color(0xfff8c561),
      // extendBody: true,
      bottomNavigationBar: Selector<MessageViewModel, int>(
        selector: (_, vm) => vm.unreadCount,
        builder: (context, unreadMessages, _) {
          final activeIcons = [
            Center(
              child: Icon(
                (isDonor || isNgo) ? Icons.pets : Icons.favorite,
                color: Colors.white,
              ),
            ),
            Center(
              child: Icon(
                isNgo ? Icons.radar : Icons.search,
                color: Colors.white,
              ),
            ),
            const Center(child: Icon(Icons.home, color: Colors.white)),
            Center(
              child: MessageNavIcon(
                icon: Icons.message,
                unreadCount: unreadMessages,
              ),
            ),
            const Center(child: Icon(Icons.person, color: Colors.white)),
          ];

          final inactiveIcons = [
            Center(
              child: Icon(
                (isDonor || isNgo) ? Icons.pets : Icons.favorite,
                color: Colors.white,
              ),
            ),
            Center(
              child: Icon(
                isNgo ? Icons.radar : Icons.search,
                color: Colors.white,
              ),
            ),
            const Center(child: Icon(Icons.home, color: Colors.white)),
            Center(
              child: MessageNavIcon(
                icon: Icons.message_rounded,
                unreadCount: unreadMessages,
              ),
            ),
            const Center(child: Icon(Icons.person, color: Colors.white)),
          ];

          return CircleNavBar(
            activeIcons: activeIcons,
            inactiveIcons: inactiveIcons,
            color: const Color.fromARGB(255, 99, 34, 10),
            height: 50,
            circleWidth: 50,
            activeIndex: viewModel.tabIndex,
            onTap: (index) async {
              if (isDonor && !isNgo && index == 1) {
                await showSwitchToAdopterPrompt(context);
                return;
              }
              viewModel.tabIndex = index;
              pageController.jumpToPage(viewModel.tabIndex);
              if (index == 2) viewModel.getPets();
            },
            padding: EdgeInsets.zero,
            cornerRadius: const BorderRadius.only(
              topLeft: Radius.circular(8),
              topRight: Radius.circular(8),
              bottomRight: Radius.circular(0),
              bottomLeft: Radius.circular(0),
            ),
            shadowColor: const Color(0xFF3E2723),
            elevation: 10,
          );
        },
      ),
      body: PageView(
        controller: pageController,
        onPageChanged: (v) {
          viewModel.tabIndex = v;
          if (v == 2 && mounted) {
            context.read<NotificationViewModel>().fetchNotifications(silent: true);
          }
        },
        children: [
          isDonor
              ? const MyPetsPage()
              : (isNgo
                  ? NgoHybridPetsPage(onExplore: goHome)
                  : AdopterHybridPetsPage(
                      onExplore: () {
                        viewModel.tabIndex = 1;
                        pageController.jumpToPage(1);
                      },
                    )),
          isNgo
              ? const StrayRadarScreen(
                  key: ValueKey('ngo_radar'),
                  showBackButton: false,
                )
              : const SearchPage(key: ValueKey('adopter_search')),
          const HomePage(),
          const MessageInfo(),
          ProfilePage(),
        ],
      ),
    );
  }
}

class NgoHybridPetsPage extends StatefulWidget {
  final VoidCallback? onExplore;
  const NgoHybridPetsPage({super.key, this.onExplore});

  @override
  State<NgoHybridPetsPage> createState() => _NgoHybridPetsPageState();
}

class _NgoHybridPetsPageState extends State<NgoHybridPetsPage> {
  int _selectedTab = 0; // 0: My Shelter Pets, 1: Saved Favorites

  @override
  Widget build(BuildContext context) {
    const espresso = Color(0xFF3D1B00);
    const cream = Color(0xFFF7EEDD);

    return Scaffold(
      backgroundColor: const Color(0xfffbf9f6),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: SafeArea(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFEFE6DA), width: 1)),
            ),
            child: Container(
              decoration: BoxDecoration(
                color: cream,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedTab = 0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _selectedTab == 0 ? espresso : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.pets,
                              size: 16,
                              color: _selectedTab == 0 ? Colors.white : espresso,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'My Shelter Pets',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _selectedTab == 0 ? Colors.white : espresso,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedTab = 1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _selectedTab == 1 ? espresso : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.favorite,
                              size: 16,
                              color: _selectedTab == 1 ? Colors.white : espresso,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Saved Favorites',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _selectedTab == 1 ? Colors.white : espresso,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: _selectedTab == 0
          ? const MyPetsPage(isNgo: true)
          : FavouritePage(
              title: 'Favourites',
              onBack: () => setState(() => _selectedTab = 0),
              onExplore: widget.onExplore,
            ),
    );
  }
}

class AdopterHybridPetsPage extends StatefulWidget {
  final VoidCallback? onExplore;
  const AdopterHybridPetsPage({super.key, this.onExplore});

  @override
  State<AdopterHybridPetsPage> createState() => _AdopterHybridPetsPageState();
}

class _AdopterHybridPetsPageState extends State<AdopterHybridPetsPage> {
  int _selectedTab = 0; // 0: My Adopted Pets, 1: Saved Favorites

  @override
  Widget build(BuildContext context) {
    const espresso = Color(0xFF3D1B00);
    const cream = Color(0xFFF7EEDD);

    return Scaffold(
      backgroundColor: const Color(0xfffbf9f6),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: SafeArea(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Color(0xFFEFE6DA), width: 1)),
            ),
            child: Container(
              decoration: BoxDecoration(
                color: cream,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedTab = 0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _selectedTab == 0 ? espresso : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.pets,
                              size: 16,
                              color: _selectedTab == 0 ? Colors.white : espresso,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'My Adopted Pets',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _selectedTab == 0 ? Colors.white : espresso,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedTab = 1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _selectedTab == 1 ? espresso : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.favorite,
                              size: 16,
                              color: _selectedTab == 1 ? Colors.white : espresso,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Saved Favorites',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: _selectedTab == 1 ? Colors.white : espresso,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: _selectedTab == 0
          ? MyAdoptedPetsView(onExplore: widget.onExplore)
          : FavouritePage(
              title: 'Favourites',
              onBack: () => setState(() => _selectedTab = 0),
              onExplore: widget.onExplore,
            ),
    );
  }
}

class MessageNavIcon extends StatelessWidget {
  final IconData icon;
  final int unreadCount;

  const MessageNavIcon({
    super.key,
    required this.icon,
    required this.unreadCount,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Icon(icon, color: Colors.white),
          if (unreadCount > 0)
            Positioned(
              top: -6,
              right: -10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                decoration: BoxDecoration(
                  color: Colors.redAccent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1.2),
                ),
                child: Text(
                  unreadCount > 99 ? '99+' : '$unreadCount',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    height: 1.1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
