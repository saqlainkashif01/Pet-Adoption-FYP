// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/selection_box_model.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/notification_view_model.dart';
import 'package:petadoption/views/widgets/home_drawer.dart';
import 'package:provider/provider.dart';
import 'package:petadoption/viewModel/admin_view_models/admin_view_model.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  bool _isSearching = false;
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AdminViewModel>();
    final List<Widget> listItems = [];

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<NotificationViewModel>().fetchNotifications(silent: true);
      }
    });

    final query = _searchQuery.trim().toLowerCase();
    final displayedBoxes = query.isEmpty
        ? viewModel.boxes
        : viewModel.boxes.where((box) {
            final matchesBox = box.name.toLowerCase().contains(query);
            final subItems = viewModel.subItemsMap[box.id] ?? [];
            final matchesSub =
                subItems.any((sub) => sub.toLowerCase().contains(query));
            return matchesBox || matchesSub;
          }).toList();

    for (final box in displayedBoxes) {
      listItems.add(_buildMainBox(box, viewModel));
      if (viewModel.expandedBoxId == box.id) {
        final subItems = viewModel.subItemsMap[box.id] ?? [];
        for (final sub in subItems) {
          listItems.add(_buildSubItem(sub, viewModel));
        }
      }
    }

    if (displayedBoxes.isEmpty) {
      listItems.add(
        Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 48),
            child: Text(
              "No modules match '$_searchQuery'",
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF5D1F00),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      drawer: const HomeDrawer(),
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
              fit: BoxFit.cover, image: AssetImage('assets/images/bg.png')),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 40),
            if (_isSearching)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      autofocus: true,
                      onChanged: (val) => setState(() => _searchQuery = val),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        hintText: 'Search admin modules...',
                        prefixIcon: const Icon(Icons.search,
                            color: Color(0xFF5D1F00)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              const BorderSide(color: Color(0xFF5D1F00)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() {
                      _isSearching = false;
                      _searchQuery = '';
                    }),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: const Color(0xFF5D1F00),
                      ),
                      child: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildAdminNotificationBell(context),
                ],
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Left Side: [Menu Drawer Icon (☰)] followed immediately by [Search Icon (🔍)]
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Builder(
                        builder: (scaffoldContext) => GestureDetector(
                          onTap: () {
                            Scaffold.of(scaffoldContext).openDrawer();
                          },
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              color: const Color(0xFF5D1F00),
                            ),
                            child: const Icon(
                              Icons.menu,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => setState(() => _isSearching = true),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: const Color(0xFF5D1F00),
                          ),
                          child: const Icon(
                            Icons.search,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Center: Title
                  const Expanded(
                    child: Center(
                      child: Text(
                        "Admin Dashboard",
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF5D1F00),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),

                  // Right Side: Logout and [Notification Bell Icon + Unread Count Badge] on the far right
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () {
                          viewModel.logout();
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: const Color(0xFF5D1F00),
                          ),
                          child: const Icon(
                            Icons.logout_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildAdminNotificationBell(context),
                    ],
                  ),
                ],
              ),
            const SizedBox(height: 10),
            Divider(
              color: Color(0xFF5D1F00),
              thickness: 2,
            ),
            Expanded(
              child: ListView(
                children: listItems,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainBox(SelectionBox box, AdminViewModel viewModel) {
    final isExpanded = viewModel.expandedBoxId == box.id;

    return GestureDetector(
      onTap: () => viewModel.toggleBox(box.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: isExpanded
              ? const LinearGradient(
                  colors: [Color(0xFF3D1B00), Color(0xFFFF7700)],
                )
              : LinearGradient(
                  colors: [Colors.grey, Colors.grey.shade400],
                ),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 4,
              offset: Offset(0, 2),
            )
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Image.asset(box.image, fit: BoxFit.contain),
            ),
            Expanded(
              child: Text(
                box.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(
              isExpanded ? Icons.expand_less : Icons.expand_more,
              color: Colors.white,
            )
          ],
        ),
      ),
    );
  }

  Widget _buildSubItem(String label, AdminViewModel viewModel) {
    return GestureDetector(
      onTap: () => viewModel.onSubItemTapped(label),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          border: Border.all(color: Color(0xFF5D1F00), width: 1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF5D1F00),
                ),
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 30,
              color: Colors.brown,
            )
          ],
        ),
      ),
    );
  }

  Widget _buildAdminNotificationBell(BuildContext context) {
    final notifVm = context.watch<NotificationViewModel>();
    final count = notifVm.unreadCount;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        GestureDetector(
          onTap: () async {
            await locator<NavigationService>().pushNamed(
              Routes.notifications,
              data: null,
              args: TransitionType.slideRight,
            );
            if (context.mounted) {
              context.read<NotificationViewModel>().fetchNotifications(silent: true);
            }
          },
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: const Color(0xFF5D1F00),
            ),
            child: const Icon(
              Icons.notifications_outlined,
              color: Colors.white,
            ),
          ),
        ),
        if (count > 0)
          Positioned(
            top: -4,
            right: -4,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                decoration: BoxDecoration(
                  color: const Color(0xFFD32F2F),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Center(
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
