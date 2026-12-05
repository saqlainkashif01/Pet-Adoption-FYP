import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/admin_ui.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/selection_box_model.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/viewModel/notification_view_model.dart';
import 'package:provider/provider.dart';
import 'package:petadoption/viewModel/admin_view_models/admin_view_model.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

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
                color: AdminTheme.textPrimary,
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AdminTheme.bgCream,
      body: Column(
        children: [
          AdminHeader(
            title: "Admin Dashboard",
            centerTitle: true,
            actions: [
              _buildAdminNotificationBell(context),
              const SizedBox(width: 8),
              Material(
                color: Colors.white.withValues(alpha: 0.18),
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: () => viewModel.logout(),
                  customBorder: const CircleBorder(),
                  child: const SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(
                      Icons.logout_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
          ),
          AdminSearchBar(
            controller: _searchController,
            onChanged: (val) => setState(() => _searchQuery = val),
            onClear: () => setState(() => _searchQuery = ''),
            hintText: 'Search admin modules...',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              children: listItems,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainBox(SelectionBox box, AdminViewModel viewModel) {
    final isExpanded = viewModel.expandedBoxId == box.id;

    return AdminCard(
      onTap: () => viewModel.toggleBox(box.id),
      gradient: isExpanded ? AdminTheme.headerGradient : null,
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AdminTheme.cardBorder, width: 1),
            ),
            child: Image.asset(box.image, fit: BoxFit.contain),
          ),
          Expanded(
            child: Text(
              box.name,
              style: TextStyle(
                color: isExpanded ? Colors.white : AdminTheme.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Icon(
            isExpanded ? Icons.expand_less : Icons.expand_more,
            color: isExpanded ? Colors.white : AdminTheme.espressoDark,
          ),
        ],
      ),
    );
  }

  Widget _buildSubItem(String label, AdminViewModel viewModel) {
    return AdminCard(
      onTap: () => viewModel.onSubItemTapped(label),
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      borderRadius: 12,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AdminTheme.textPrimary,
              ),
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            size: 22,
            color: AdminTheme.espressoDark,
          ),
        ],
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
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.18),
            ),
            child: const Icon(
              Icons.notifications_outlined,
              color: Colors.white,
              size: 20,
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
