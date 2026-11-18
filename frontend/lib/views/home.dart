import '../custom_widgets/mode_switch_prompt.dart';
import 'package:circle_nav_bar/circle_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/viewModel/home_view_model.dart';
import 'package:petadoption/viewModel/message_view_model.dart';
import 'package:petadoption/views/message_info.dart';
import 'package:petadoption/views/profile_page.dart';
import 'package:petadoption/views/home_page.dart';
import 'package:provider/provider.dart';
import 'favourite_page.dart';
import 'my_pets_page.dart';
import 'search_page.dart';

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
    final messageViewModel = context.watch<MessageViewModel>();
    final unreadMessages = messageViewModel.unreadCount;
    final isDonor = viewModel.isDonor;

    final activeIcons = [
      Center(
        child: Icon(
          isDonor ? Icons.pets : Icons.favorite,
          color: Colors.white,
        ),
      ),
      const Center(child: Icon(Icons.search, color: Colors.white)),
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
          isDonor ? Icons.pets : Icons.favorite,
          color: Colors.white,
        ),
      ),
      const Center(child: Icon(Icons.search, color: Colors.white)),
      const Center(child: Icon(Icons.home, color: Colors.white)),
      Center(
        child: MessageNavIcon(
          icon: Icons.message_rounded,
          unreadCount: unreadMessages,
        ),
      ),
      const Center(child: Icon(Icons.person, color: Colors.white)),
    ];

    return Scaffold(
      key: scaffoldKey,
      appBar: null,
      backgroundColor: const Color(0xfff8c561),
      // extendBody: true,
      bottomNavigationBar: CircleNavBar(
        activeIcons: activeIcons,
        inactiveIcons: inactiveIcons,
        color: const Color.fromARGB(255, 99, 34, 10),
        height: 50,
        circleWidth: 50,
        activeIndex: viewModel.tabIndex,
        onTap: (index) async {
          if (isDonor && index == 1) {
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
      ),
      body: PageView(
        controller: pageController,
        onPageChanged: (v) {
          viewModel.tabIndex = v;
        },
        children: [
          isDonor
              ? const MyPetsPage()
              : FavouritePage(
                  onBack: goHome,
                  onExplore: goHome,
                ),
          const SearchPage(),
          const HomePage(),
          MessageInfo(),
          ProfilePage(),
        ],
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
