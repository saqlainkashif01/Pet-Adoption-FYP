import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../custom_widgets/app_back_button.dart';
import '../custom_widgets/pet_match_loader.dart';
import '../helpers/locator.dart';
import '../models/response_models/notification_item.dart';
import '../services/navigation_service.dart';
import '../viewModel/message_view_model.dart';
import '../viewModel/notification_view_model.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const Color espresso = Color(0xFF411801);
  static const Color amber = Color(0xFFFF9B04);
  static const Color cream = Color(0xFFFFF7ED);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<NotificationViewModel>().fetchNotifications(silent: false);
      }
    });
  }

  void _handleNotificationTap(NotificationItem item) {
    if (!item.isRead) {
      context.read<NotificationViewModel>().markAsRead(item);
    }

    final nav = locator<NavigationService>();
    final activeRole = context.read<NotificationViewModel>().activeRole;

    if (item.isReturnRequest) {
      _handleReturnRequestTap(item, nav, activeRole);
    } else if (item.isChat) {
      _handleChatTap(item, nav);
    } else if (item.isStrayAlert) {
      nav.pushNamed(Routes.strayRadar, data: item.referenceId, args: TransitionType.slideRight);
    } else if (item.isWelfare) {
      nav.pushNamed(Routes.welfareMonitor, data: item.referenceId, args: TransitionType.slideRight);
    } else if (item.isAdoption) {
      _handleAdoptionTap(item, nav, activeRole);
    } else if (item.isPayment) {
      nav.pushNamed(Routes.transferPayments, data: item.referenceId, args: TransitionType.slideRight);
    } else if (item.isKyc) {
      nav.pushNamed(Routes.userverification, data: null, args: TransitionType.slideRight);
    } else if (item.isMatch) {
      nav.pushNamed(Routes.home, data: null, args: TransitionType.slideRight);
    }
  }

  Future<void> _handleChatTap(NotificationItem item, NavigationService nav) async {
    final metadata = item.data;
    final convId = metadata?['conversation_id']?.toString() ??
        metadata?['conversationId']?.toString() ??
        metadata?['chat_id']?.toString() ??
        metadata?['chatId']?.toString();
    final senderId = metadata?['sender_id']?.toString() ??
        metadata?['senderId']?.toString() ??
        metadata?['user_id']?.toString() ??
        metadata?['userId']?.toString();
    final petId = metadata?['pet_id']?.toString() ??
        metadata?['petId']?.toString();

    // Extract sender name from title if it matches "New Message from <name>"
    String? extractedSenderName;
    final title = item.title;
    final match = RegExp(r'new message from\s+(.+)$', caseSensitive: false).firstMatch(title);
    if (match != null) {
      extractedSenderName = match.group(1)?.trim();
    }

    final messageVm = locator.isRegistered<MessageViewModel>()
        ? locator<MessageViewModel>()
        : context.read<MessageViewModel>();

    await messageVm.openChatThread(
      conversationId: convId,
      chatId: convId,
      referenceId: item.referenceId?.toString(),
      senderId: senderId,
      petId: petId,
      senderName: extractedSenderName,
      metadata: metadata,
    );
  }

  void _handleReturnRequestTap(NotificationItem item, NavigationService nav, String activeRole) {
    final metadata = item.data;
    final petId = int.tryParse(metadata?['pet_id']?.toString() ?? metadata?['petId']?.toString() ?? '') ??
        item.referenceId;
    final returnRequestId = int.tryParse(
        metadata?['return_request_id']?.toString() ??
        metadata?['returnRequestId']?.toString() ??
        metadata?['request_id']?.toString() ??
        metadata?['requestId']?.toString() ?? '') ??
        item.referenceId;

    final role = activeRole.toLowerCase();
    if (role == 'ngo' || role == 'admin') {
      nav.pushNamed(
        Routes.petReturnAdmin,
        data: {
          'returnRequestId': returnRequestId,
          'petId': petId,
        },
        args: TransitionType.slideRight,
      );
    } else if (role == 'adopter') {
      if (returnRequestId != null) {
        nav.pushNamed(
          Routes.returnStatusTracker,
          data: returnRequestId,
          args: TransitionType.slideRight,
        );
      } else {
        nav.pushNamed(
          Routes.myAdoptions,
          data: null,
          args: TransitionType.slideRight,
        );
      }
    } else {
      // Default to donor: Previously Donated Pets & Return Requests
      nav.pushNamed(
        Routes.previouslyDonatedPets,
        data: {
          'initialTabIndex': 0, // 0 = Return Requests tab
          'returnRequestId': returnRequestId,
          'petId': petId,
        },
        args: TransitionType.slideRight,
      );
    }
  }

  void _handleAdoptionTap(NotificationItem item, NavigationService nav, String activeRole) {
    final titleLower = item.title.toLowerCase();
    final messageLower = item.message.toLowerCase();
    final isApplicationReview = titleLower.contains('application') ||
        titleLower.contains('applied') ||
        titleLower.contains('review') ||
        messageLower.contains('application') ||
        messageLower.contains('applied') ||
        activeRole == 'donor' ||
        activeRole == 'admin' ||
        activeRole == 'ngo';

    if (isApplicationReview && (activeRole == 'donor' || activeRole == 'admin' || activeRole == 'ngo')) {
      nav.pushNamed(Routes.applicationadmin, data: item.referenceId, args: TransitionType.slideRight);
    } else {
      nav.pushNamed(Routes.myAdoptions, data: item.referenceId, args: TransitionType.slideRight);
    }
  }

  ({IconData icon, Color color, Color bg, String label}) _getCategoryMeta(NotificationItem item) {
    if (item.isCritical) {
      return (
        icon: Icons.emergency_rounded,
        color: const Color(0xFFD32F2F),
        bg: const Color(0xFFFFEBEE),
        label: 'CRITICAL ALERT',
      );
    } else if (item.isStrayAlert) {
      return (
        icon: Icons.radar_rounded,
        color: const Color(0xFFE65100),
        bg: const Color(0xFFFFF3E0),
        label: 'STRAY RESCUE',
      );
    } else if (item.isReturnRequest) {
      return (
        icon: Icons.assignment_return_rounded,
        color: const Color(0xFFD97706),
        bg: const Color(0xFFFEF3C7),
        label: 'RETURN REQUEST',
      );
    } else if (item.isChat) {
      return (
        icon: Icons.chat_bubble_outline_rounded,
        color: const Color(0xFF1E88E5),
        bg: const Color(0xFFE3F2FD),
        label: 'MESSAGE',
      );
    } else if (item.isAdoption) {
      return (
        icon: Icons.pets_rounded,
        color: const Color(0xFFD84315),
        bg: const Color(0xFFFBE9E7),
        label: 'ADOPTION',
      );
    } else if (item.isPayment) {
      return (
        icon: Icons.payments_outlined,
        color: const Color(0xFF2E7D32),
        bg: const Color(0xFFE8F5E9),
        label: 'PAYMENT',
      );
    } else if (item.isMeetup) {
      return (
        icon: Icons.handshake_outlined,
        color: const Color(0xFF00897B),
        bg: const Color(0xFFE0F2F1),
        label: 'MEETUP',
      );
    } else if (item.isMatch) {
      return (
        icon: Icons.auto_awesome_rounded,
        color: const Color(0xFF8E24AA),
        bg: const Color(0xFFF3E5F5),
        label: 'PET MATCH',
      );
    } else if (item.isKyc) {
      return (
        icon: Icons.verified_user_outlined,
        color: const Color(0xFF0288D1),
        bg: const Color(0xFFE1F5FE),
        label: 'VERIFICATION',
      );
    } else if (item.isWelfare) {
      return (
        icon: Icons.health_and_safety_outlined,
        color: const Color(0xFFC2185B),
        bg: const Color(0xFFFCE4EC),
        label: 'WELFARE',
      );
    }

    return (
      icon: Icons.notifications_none_rounded,
      color: espresso,
      bg: cream,
      label: 'NOTIFICATION',
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<NotificationViewModel>();
    final notifications = vm.notifications;
    final hasUnread = vm.hasUnread;

    return Scaffold(
      backgroundColor: const Color(0xFFF9F7F4),
      appBar: AppBar(
        backgroundColor: espresso,
        elevation: 0,
        leading: const AppBackButton(color: Colors.white),
        title: const Text(
          'Notifications',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          if (hasUnread)
            TextButton.icon(
              onPressed: () => context.read<NotificationViewModel>().markAllAsRead(),
              icon: const Icon(Icons.done_all_rounded, color: Colors.white, size: 18),
              label: const Text(
                'Mark all read',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 22),
            onPressed: () => vm.fetchNotifications(silent: false),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (vm.isLoading && notifications.isEmpty) {
            return const Center(
              child: PetMatchLoader(message: 'Loading notification alerts...'),
            );
          }

          if (notifications.isEmpty) {
            return RefreshIndicator(
              color: amber,
              onRefresh: () => vm.fetchNotifications(silent: true),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(height: MediaQuery.of(context).size.height * 0.2),
                  _buildEmptyState(),
                ],
              ),
            );
          }

          return RefreshIndicator(
            color: amber,
            onRefresh: () => vm.fetchNotifications(silent: true),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              itemCount: notifications.length + (hasUnread ? 1 : 0),
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (hasUnread && index == 0) {
                  return _buildMarkAllReadBanner(context, vm.unreadCount);
                }
                final itemIndex = hasUnread ? index - 1 : index;
                final item = notifications[itemIndex];
                return _buildNotificationCard(item);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildMarkAllReadBanner(BuildContext context, int unreadCount) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: cream,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: amber.withOpacity(0.35)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: amber.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.notifications_active_rounded, color: espresso, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$unreadCount unread notification${unreadCount > 1 ? 's' : ''}',
              style: const TextStyle(
                color: espresso,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
          TextButton(
            onPressed: () => context.read<NotificationViewModel>().markAllAsRead(),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              backgroundColor: espresso,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text(
              'Mark all read',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: cream,
                shape: BoxShape.circle,
                border: Border.all(color: amber.withOpacity(0.4), width: 2),
              ),
              child: const Icon(
                Icons.notifications_none_rounded,
                size: 44,
                color: espresso,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No notifications yet',
              style: TextStyle(
                color: espresso,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'You\'re all caught up! Cross-role notifications for adoptions, messages, payments, meetups, stray reports, and pet matches will appear right here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationCard(NotificationItem item) {
    final isUnread = !item.isRead;
    final meta = _getCategoryMeta(item);

    final cardBg = isUnread ? cream : Colors.white;
    final borderColor = isUnread
        ? (item.isCritical ? Colors.red.shade200 : amber.withOpacity(0.45))
        : Colors.grey.shade200;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _handleNotificationTap(item),
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: isUnread ? 1.5 : 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isUnread ? 0.05 : 0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Category Icon Avatar
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: meta.bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Icon(meta.icon, color: meta.color, size: 24),
                ),
              ),
              const SizedBox(width: 12),

              // Title, Category Chip, Message & Timestamp
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Category pill
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: meta.bg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: meta.color.withOpacity(0.3), width: 0.8),
                          ),
                          child: Text(
                            meta.label,
                            style: TextStyle(
                              color: meta.color,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (isUnread) ...[
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: item.isCritical ? Colors.red.shade700 : amber,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          item.timeAgo,
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.title,
                      style: TextStyle(
                        color: espresso,
                        fontWeight: isUnread ? FontWeight.bold : FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.message,
                      style: TextStyle(
                        color: Colors.grey.shade800,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
