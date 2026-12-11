import 'dart:math' show min;
import 'dart:ui';

import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:petadoption/models/request_models/message_model.dart';
import 'package:petadoption/views/widgets/meetups_bottom_sheets.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../custom_widgets/custom_button.dart';
import '../helpers/locator.dart';
import '../services/navigation_service.dart';
import '../viewModel/message_view_model.dart'; // adjust path
import 'message_info.dart';

class MessagePage extends StatefulWidget {
  const MessagePage({super.key});
  @override
  State<MessagePage> createState() => _MessagePageState();
}

class _MessagePageState extends State<MessagePage> {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  late final MessageViewModel _viewModel;
  late final TextEditingController _messageController;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _viewModel = context.read<MessageViewModel>();
    _messageController = TextEditingController();
    _focusNode = FocusNode(
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.enter &&
            !HardwareKeyboard.instance.isShiftPressed) {
          _sendCurrentMessage();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
    );
    if (_viewModel.senderId != null && _viewModel.receiverId != null) {
      _viewModel.initSocket(_viewModel.senderId!, _viewModel.receiverId!);
    }
    if (_viewModel.activePetId != null &&
        _viewModel.activePetId!.trim().isNotEmpty) {
      _viewModel.fetchActivePet();
      _viewModel.fetchActiveAdoptionApplication();
    }
  }

  @override
  void dispose() {
    _viewModel.disposeSocket();
    _messageController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _sendCurrentMessage() async {
    if (_viewModel.sendingMessage) return;
    final content = _messageController.text.trim();
    if (content.isEmpty ||
        _viewModel.senderId == null ||
        _viewModel.receiverId == null) {
      return;
    }
    final msg = MessageModel(
      senderId: _viewModel.senderId!,
      receiverId: _viewModel.receiverId!,
      content: content,
      timestamp: DateTime.now(),
      petId: _viewModel.activePetId,
    );
    if (await _viewModel.sendMessage(msg)) {
      if (_messageController.text.trim() == content) {
        _messageController.clear();
      }
    }
  }

  final Color lightBrown = const Color(0xFFD7CCC8);
  final Color darkBrown = const Color(0xFF5D4037);
  final Color softGrey = const Color(0xFF757575);
  final Color pageBackground = const Color(0xFFFDF6EC);

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        key: scaffoldKey,
        resizeToAvoidBottomInset: true,
        backgroundColor: pageBackground,

        // 🔥 Drawer added here
        endDrawer: Drawer(
          width: min(MediaQuery.of(context).size.width * 0.68, 280),
          backgroundColor: Colors.transparent,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF1C0B00).withValues(alpha: 0.9),
                  Color(0xFF3D1B00).withValues(alpha: 0.95),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                      child: Container(
                        width: double.infinity,
                        margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                        padding: const EdgeInsets.symmetric(
                            vertical: 12, horizontal: 16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFF3D1B00).withValues(alpha: 0.6),
                              Color(0xFFFF7700).withValues(alpha: 0.4),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: Colors.orangeAccent.withValues(alpha: 0.4)),
                        ),
                        child: const Center(
                          child: Text(
                            'Active Events',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Consumer<MessageViewModel>(
                      builder: (context, viewModel, _) =>
                          viewModel.listItems.isNotEmpty
                              ? ListView.builder(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  itemCount: viewModel.listItems.length,
                                  itemBuilder: (context, index) =>
                                      AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 300),
                                    height: 46,
                                    margin:
                                        const EdgeInsets.symmetric(vertical: 5),
                                    decoration: BoxDecoration(
                                      color: Color(0xFF4A2C18)
                                          .withValues(alpha: 0.8),
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.2),
                                          blurRadius: 6,
                                          offset: const Offset(2, 4),
                                        ),
                                      ],
                                    ),
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        hoverColor: Colors.orange
                                            .withValues(alpha: 0.1),
                                        splashColor: Colors.orange
                                            .withValues(alpha: 0.2),
                                        onTap: () {
                                          Navigator.of(context).pop();
                                          viewModel.onMenuItemTap(
                                              viewModel.listItems[index],
                                              context);
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 14),
                                          child: Align(
                                            alignment: Alignment.centerLeft,
                                            child: Text(
                                              viewModel.listItems[index],
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white70,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              : const Center(
                                  child: Text(
                                    "No Events Scheduled",
                                    style: TextStyle(
                                      color: Colors.orangeAccent,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        body: SafeArea(
          child: Column(
            children: [
              Consumer<MessageViewModel>(
                builder: (context, viewModel, _) =>
                    _buildHeader(context, viewModel),
              ),
              Consumer<MessageViewModel>(
                builder: (context, viewModel, _) {
                  if (viewModel.activePetId != null &&
                      viewModel.activePetId!.trim().isNotEmpty) {
                    return _buildPetActionBar(context, viewModel);
                  }
                  return const SizedBox.shrink();
                },
              ),
              const SizedBox(height: 10),
              Expanded(
                child: Consumer<MessageViewModel>(
                  builder: (context, viewModel, _) => ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: viewModel.messages?.length ?? 0,
                    itemBuilder: (context, index) {
                      final message =
                          viewModel.messages!.reversed.toList()[index];
                      final isSender =
                          message.senderId == viewModel.user!.userId;
                      return _buildMessageBubble(message, isSender);
                    },
                  ),
                ),
              ),
              _buildInputBar(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, MessageViewModel viewModel) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [darkBrown, Colors.orange.shade700],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          InkWell(
            onTap: () async {
              Navigator.of(context).pop();
            },
            child: const Icon(
              Icons.arrow_back_ios_new_sharp,
              size: 20,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          CircleAvatar(
            radius: 24,
            backgroundColor: Colors.white,
            child: viewModel.currentInfo != null &&
                    viewModel.currentInfo!.profileImage != null &&
                    viewModel.currentInfo!.profileImage!.isNotEmpty
                ? ClipOval(
                    child: AppNetworkImage(
                      imageUrl: viewModel.currentInfo!.profileImage!,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => const Center(
                        child: CupertinoActivityIndicator(
                          radius: 12,
                          color: Color(0xFF3E2723),
                        ),
                      ),
                      errorWidget: (context, url, error) => const Icon(
                        Icons.person,
                        color: Colors.black,
                      ),
                    ),
                  )
                : const Icon(Icons.person, color: Colors.black),
          ),
          const SizedBox(width: 12),
          // Wrap the name, role, location inside a Flexible to prevent overflow
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  viewModel.reciverInfo?.name ?? "N/A",
                  style: const TextStyle(fontSize: 16, color: Colors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (viewModel.currentInfo?.petName != null &&
                    viewModel.currentInfo!.petName!.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Pet: ${viewModel.currentInfo!.petName!}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.amberAccent,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        viewModel.reciverInfo?.role ?? "",
                        style: const TextStyle(
                            fontSize: 12, color: Colors.white70),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.location_on,
                              color: Colors.white, size: 14),
                          const SizedBox(width: 4),
                          // Location text wrapped in Flexible to allow wrapping
                          Expanded(
                            child: Text(
                              viewModel.reciverInfo?.location ??
                                  "Not Specified",
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.white70),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Delete Chat',
            onPressed: () async {
              final targetUserId =
                  viewModel.currentInfo?.userId ?? viewModel.receiverId;
              if (targetUserId == null || targetUserId.trim().isEmpty) return;
              final confirmed = await showDeleteChatConfirmationDialog(context);
              if (!confirmed || !context.mounted) return;
              final deleted = await viewModel.deleteConversation(
                otherUserId: targetUserId,
                petId: viewModel.currentInfo?.petId ?? viewModel.activePetId,
                petName:
                    viewModel.currentInfo?.petName ?? viewModel.activePet?.name,
              );
              if (deleted && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Chat deleted'),
                    duration: Duration(seconds: 2),
                  ),
                );
                Navigator.of(context).pop();
              }
            },
            icon: const Icon(Icons.delete_outline, color: Colors.white),
          ),
          // Menu button always visible
          IconButton(
            onPressed: () async {
              await viewModel.drawerLogic();
              scaffoldKey.currentState!.openEndDrawer();
            },
            icon: const Icon(Icons.menu, color: Colors.white),
          ),
        ],
      ),
    );
  }

  String _formatMeetupTime(String? rawTime) {
    if (rawTime == null || rawTime.trim().isEmpty) return 'Time TBD';
    final parsed = DateTime.tryParse(rawTime.trim())?.toLocal();
    if (parsed == null) return rawTime.trim();
    return DateFormat('EEE, MMM d • h:mm a').format(parsed);
  }

  Widget _buildPetActionBar(BuildContext context, MessageViewModel viewModel) {
    final pet = viewModel.activePet;
    final petName = pet?.name ?? viewModel.currentInfo?.petName ?? 'Pet';
    final petImage = pet?.image ?? viewModel.currentInfo?.petImage;
    final rawApp = viewModel.activeAdoptionApplication;
    final currentUserId =
        (viewModel.user?.userId ?? viewModel.senderId ?? '').trim();
    final otherUserId =
        (viewModel.receiverId ?? viewModel.currentInfo?.userId ?? '').trim();
    final activePetId =
        (viewModel.activePetId ?? viewModel.currentInfo?.petId ?? '').trim();
    final petOwnerId =
        (pet?.donorId ?? viewModel.currentInfo?.donorId ?? '').trim();
    final isMyPetListing = currentUserId.isNotEmpty &&
        petOwnerId.isNotEmpty &&
        petOwnerId == currentUserId;
    final rawAppPetId = (rawApp?['pet_id']?.toString() ?? '').trim();
    final rawAppAdopterId = (rawApp?['adopter_id']?.toString() ?? '').trim();
    final rawAppDonorId = (rawApp?['donor_id']?.toString() ?? '').trim();
    final resolvedDonorId =
        rawAppDonorId.isNotEmpty ? rawAppDonorId : petOwnerId;
    final bool matchesThreadApp = rawApp != null &&
        activePetId.isNotEmpty &&
        rawAppPetId == activePetId &&
        rawAppAdopterId.isNotEmpty &&
        currentUserId.isNotEmpty &&
        otherUserId.isNotEmpty &&
        ((rawAppAdopterId == otherUserId &&
                resolvedDonorId == currentUserId) ||
            (rawAppAdopterId == currentUserId &&
                resolvedDonorId == otherUserId));
    final app = matchesThreadApp ? rawApp : null;

    final petStatusRaw =
        (pet?.status ?? viewModel.currentInfo?.petStatus ?? '')
            .trim()
            .toLowerCase();
    final isAdopted = petStatusRaw == 'adopted' ||
        pet?.isAdopted == true ||
        pet?.isAdoptedClean == true;

    final appStatus = (app?['status']?.toString() ?? '').trim().toLowerCase();
    final appAdopterId = (app?['adopter_id']?.toString() ?? '').trim();
    final appDonorId = (app?['donor_id']?.toString() ?? '').trim();

    final adoptedByUserId = (pet?.adoptedBy ??
            pet?.adopterId ??
            viewModel.currentInfo?.adoptedBy ??
            app?['adopted_by_user_id']?.toString() ??
            (appStatus == 'completed' ? appAdopterId : null) ??
            '')
        .trim();

    final isSentByMe =
        app != null && currentUserId.isNotEmpty && appAdopterId == currentUserId;
    final isReceivedForMyPet = app != null &&
        !isSentByMe &&
        currentUserId.isNotEmpty &&
        (appDonorId == currentUserId || petOwnerId == currentUserId);
    final isAppPending = app != null && appStatus.contains('pending');
    final isAppApproved = app != null && appStatus.trim() == 'approved';
    final isApplicantVerified = app != null &&
        (app['is_kyc_verified'] == true ||
            (app['adopter_role'] ?? '').toString().toLowerCase() == 'ngo');
    final canApproveOnCard =
        isReceivedForMyPet && isAppPending && isApplicantVerified;
    final activeMeetup = viewModel.meets;
    final meetupPetId = (activeMeetup?.petId?.toString() ?? '').trim();
    final meetupDonorId = (activeMeetup?.donorId?.toString() ?? '').trim();
    final meetupAdopterId = (activeMeetup?.adopterId?.toString() ?? '').trim();
    final meetupStatus = (activeMeetup?.status ?? '').trim().toLowerCase();

    final bool matchesThreadMeetup = activeMeetup != null &&
        activePetId.isNotEmpty &&
        meetupPetId == activePetId &&
        currentUserId.isNotEmpty &&
        otherUserId.isNotEmpty &&
        ((meetupAdopterId == currentUserId && meetupDonorId == otherUserId) ||
            (meetupAdopterId == otherUserId && meetupDonorId == currentUserId));

    final bool isDonorOwner = isMyPetListing ||
        isReceivedForMyPet ||
        (matchesThreadMeetup && meetupDonorId == currentUserId);

    final bool isWinningAdopterChat = isAdopted &&
        adoptedByUserId.isNotEmpty &&
        ((isDonorOwner && adoptedByUserId == otherUserId) ||
            (!isDonorOwner &&
                currentUserId.isNotEmpty &&
                adoptedByUserId == currentUserId));

    final bool allowMeetupCard = !isAdopted || isWinningAdopterChat;
    const activeMeetupStatuses = {
      'proposed',
      'scheduled',
      'confirmed',
      'reschedule_requested',
      'in_progress',
    };
    final bool hasActiveMeetup = allowMeetupCard &&
        matchesThreadMeetup &&
        activeMeetupStatuses.contains(meetupStatus);
    final bool isScheduledOrConfirmedMeetup = allowMeetupCard &&
        matchesThreadMeetup &&
        (meetupStatus == 'scheduled' ||
            meetupStatus == 'confirmed' ||
            meetupStatus == 'in_progress');

    final hasMeetupForThisApp = allowMeetupCard &&
        matchesThreadMeetup &&
        !['declined', 'cancelled'].contains(
            (activeMeetup.status ?? 'proposed').toLowerCase().trim());

    final bool isApprovedAdopter = !isDonorOwner &&
        (isWinningAdopterChat ||
            (!isAdopted &&
                ((isSentByMe &&
                        (appStatus == 'approved' || appStatus == 'completed')) ||
                    (matchesThreadMeetup &&
                        meetupAdopterId == currentUserId))));

    String firstNonEmpty(List<String?> candidates, String fallback) {
      for (final c in candidates) {
        if (c != null && c.trim().isNotEmpty) return c.trim();
      }
      return fallback;
    }

    final adopterDisplayName = firstNonEmpty([
      activeMeetup?.adopterName,
      app?['adopter_name']?.toString(),
      isDonorOwner ? viewModel.reciverInfo?.name : viewModel.user?.name,
    ], 'the adopter');

    final donorDisplayName = firstNonEmpty([
      activeMeetup?.donorName,
      app?['donor_name']?.toString(),
      !isDonorOwner ? viewModel.reciverInfo?.name : null,
    ], 'the donor');

    final bool isHandoverCompleted =
        !isScheduledOrConfirmedMeetup && isWinningAdopterChat;

    Color statusColor = const Color(0xFFFF7700);
    String statusLabel = 'In Discussion';
    Widget? actionWidget;

    if (isScheduledOrConfirmedMeetup) {
      if (isDonorOwner) {
        statusLabel = 'Meetup Scheduled';
        statusColor = const Color(0xFFE67E00);
      } else if (isApprovedAdopter) {
        statusLabel = 'Meetup Confirmed';
        statusColor = const Color(0xFFE67E00);
      } else {
        statusLabel = 'Meetup Scheduled';
        statusColor = const Color(0xFFE67E00);
      }
    } else if (hasActiveMeetup) {
      if (meetupStatus == 'reschedule_requested') {
        statusLabel = 'Reschedule Requested';
        statusColor = const Color(0xFFD97706);
      } else {
        statusLabel = 'Meetup Proposed';
        statusColor = const Color(0xFFE67E00);
      }
      if (app != null) {
        actionWidget = ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF3D1B00),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () => viewModel.reviewApplicationModal(context),
          icon: Icon(
            isReceivedForMyPet ? Icons.rate_review : Icons.assignment_outlined,
            size: 14,
          ),
          label: const Text(
            'View Application',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        );
      }
    } else if (isHandoverCompleted) {
      statusLabel = 'Adopted • Handover Complete';
      statusColor = Colors.green.shade700;
    } else if (isAdopted) {
      statusLabel = 'Adopted • No Longer Available';
      statusColor = const Color(0xFF8D6E63);
      actionWidget = null;
    } else {
      String actionText = 'Apply for Adoption';
      IconData actionIcon = Icons.pets;
      VoidCallback? onAction;

      if (app != null) {
        actionText = 'View Application';
        actionIcon = isReceivedForMyPet
            ? Icons.rate_review
            : Icons.assignment_outlined;
        onAction = () => viewModel.reviewApplicationModal(context);
      } else if (isMyPetListing) {
        actionText = 'Awaiting Application';
        actionIcon = Icons.hourglass_top;
        onAction = null;
      } else {
        actionText = 'Apply for Adoption';
        actionIcon = Icons.pets;
        onAction = () => viewModel.applyForAdoptionModal(context);
      }

      if (app != null) {
        final rawStatus = app['status']?.toString() ?? 'In Discussion';
        final s = rawStatus.toLowerCase();
        if (s.contains('approved')) {
          statusLabel = 'Approved';
          statusColor = Colors.green.shade700;
        } else if (s.contains('pending')) {
          statusColor = const Color(0xFFD97706);
          if (isApplicantVerified) {
            statusLabel = 'Pending Donor Approval';
          } else if (s.contains('identity') || s.contains('verification')) {
            statusLabel = 'Pending Identity Verification';
          } else {
            statusLabel = 'Pending Donor Approval';
          }
        } else if (s.contains('rejected')) {
          statusLabel = 'Rejected';
          statusColor = Colors.red.shade700;
        } else if (s.contains('withdrawn') || s.contains('cancelled')) {
          statusLabel = 'Withdrawn';
          statusColor = const Color(0xFF8D6E63);
        } else if (s.contains('completed')) {
          statusLabel = 'Completed';
          statusColor = const Color(0xFF5D1F00);
        } else {
          statusLabel = rawStatus;
        }
      }

      actionWidget = ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: onAction != null
              ? const Color(0xFF5D1F00)
              : Colors.grey.shade400,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: onAction,
        icon: Icon(actionIcon, size: 14),
        label: Text(
          actionText,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
        ),
      );
    }

    final showAdoptedBannerNote = isAdopted &&
        !isWinningAdopterChat &&
        !isScheduledOrConfirmedMeetup &&
        !isHandoverCompleted;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9F0),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFFF7700).withValues(alpha: 0.3),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: (petImage != null && petImage.isNotEmpty)
                    ? AppNetworkImage(
                        imageUrl: petImage,
                        width: 42,
                        height: 42,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Container(
                          width: 42,
                          height: 42,
                          color: const Color(0xFFD7CCC8),
                        ),
                        errorWidget: (_, __, ___) => Container(
                          width: 42,
                          height: 42,
                          color: const Color(0xFFD7CCC8),
                          child: const Icon(Icons.pets,
                              size: 20, color: Color(0xFF5D4037)),
                        ),
                      )
                    : Container(
                        width: 42,
                        height: 42,
                        color: const Color(0xFFD7CCC8),
                        child: const Icon(Icons.pets,
                            size: 20, color: Color(0xFF5D4037)),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      petName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Color(0xFF5D1F00),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: statusColor.withValues(alpha: 0.4),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              if (actionWidget != null) ...[
                const SizedBox(width: 8),
                actionWidget,
              ],
            ],
          ),
          if (isScheduledOrConfirmedMeetup) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF6F0),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFFE67E00).withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.event_available,
                          size: 16, color: Color(0xFFE67E00)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isDonorOwner
                              ? 'Adoption in progress with $adopterDisplayName — ready for handover verification'
                              : isApprovedAdopter
                                  ? 'Scheduled with $donorDisplayName — confirm handover at meetup'
                                  : 'Scheduled Meetup & Handover',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF3D1B00),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_formatMeetupTime(activeMeetup.time)} • ${(activeMeetup.location ?? '').trim().isNotEmpty ? activeMeetup.location!.trim() : 'Location TBD'}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF3D1B00),
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFE67E00),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => viewModel.openSecureMeetupHandover(),
                          icon: const Icon(Icons.verified_user_outlined,
                              size: 14),
                          label: Text(
                            isDonorOwner
                                ? 'Verify Handover'
                                : 'Verify Handover',
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      if (app != null) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF3D1B00),
                              side: const BorderSide(color: Color(0xFF3D1B00)),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () =>
                                viewModel.reviewApplicationModal(context),
                            icon: Icon(
                              isDonorOwner
                                  ? Icons.rate_review
                                  : Icons.assignment_outlined,
                              size: 14,
                            ),
                            label: const Text(
                              'View Application',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
          if (isHandoverCompleted) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF6F0),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.green.shade600.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.check_circle,
                          size: 16, color: Colors.green.shade700),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Successfully placed with $adopterDisplayName. Post-adoption welfare check-ins are active.',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF3D1B00),
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (app != null) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF3D1B00),
                              side: const BorderSide(color: Color(0xFF3D1B00)),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () =>
                                viewModel.reviewApplicationModal(context),
                            icon: Icon(
                              isDonorOwner
                                  ? Icons.rate_review
                                  : Icons.assignment_outlined,
                              size: 14,
                            ),
                            label: const Text(
                              'View Application',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFE67E00),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            locator<NavigationService>().pushNamed(
                              isDonorOwner
                                  ? Routes.welfareMonitor
                                  : Routes.postAdoptionCheckups,
                              data: null,
                              args: TransitionType.slideRight,
                            );
                          },
                          icon: const Icon(Icons.health_and_safety_outlined,
                              size: 14),
                          label: const Text(
                            'Check-In Progress',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (!isAdopted && !hasActiveMeetup && isReceivedForMyPet && isAppPending) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade400),
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => viewModel.reviewActiveApplication(
                      context,
                      status: 'Rejected',
                    ),
                    icon: const Icon(Icons.close, size: 14),
                    label: const Text(
                      'Reject',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: canApproveOnCard
                          ? const Color(0xFF2E7D32)
                          : Colors.grey.shade400,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: canApproveOnCard
                        ? () => viewModel.reviewActiveApplication(
                              context,
                              status: 'Approved',
                            )
                        : null,
                    icon: const Icon(Icons.check, size: 14),
                    label: const Text(
                      'Approve',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (!isAdopted &&
              !isScheduledOrConfirmedMeetup &&
              isReceivedForMyPet &&
              isAppApproved) ...[
            const SizedBox(height: 8),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: hasMeetupForThisApp
                    ? const Color(0xFF3D1B00)
                    : const Color(0xFFE67E00),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                if (hasMeetupForThisApp) {
                  showScheduleMeetupSheet(
                    context,
                    existingMeetup: activeMeetup,
                    onSuccess: () async {
                      await viewModel.drawerLogic();
                    },
                  );
                } else {
                  showScheduleMeetupSheet(
                    context,
                    initialApplication: app,
                    onSuccess: () async {
                      await viewModel.drawerLogic();
                    },
                  );
                }
              },
              icon: Icon(
                hasMeetupForThisApp
                    ? Icons.edit_calendar
                    : Icons.event_available,
                size: 14,
              ),
              label: Text(
                hasMeetupForThisApp
                    ? 'View / Reschedule Meetup'
                    : 'Schedule Meetup',
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ],
          if (!isAdopted &&
              !isScheduledOrConfirmedMeetup &&
              isSentByMe &&
              isAppApproved) ...[
            const SizedBox(height: 8),
            if (!hasMeetupForThisApp)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAF6F0),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFFE67E00).withValues(alpha: 0.4),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.hourglass_bottom,
                        size: 14, color: Color(0xFFE67E00)),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Approved! Waiting for the listing owner to schedule a meetup.',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF3D1B00),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE67E00),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () {
                  showConfirmMeetupSheet(
                    context,
                    meetup: activeMeetup,
                    onResponded: () async {
                      await viewModel.drawerLogic();
                    },
                  );
                },
                icon: const Icon(Icons.event_available, size: 14),
                label: const Text(
                  'View & Confirm Meetup',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
          ],
          if (showAdoptedBannerNote)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF3ECE7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFFD7CCC8),
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline,
                          size: 15, color: Color(0xFF8D6E63)),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'This pet has already been adopted by another family and is no longer available.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF5D4037),
                            fontWeight: FontWeight.w500,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (app != null) ...[
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF5D4037),
                              side: const BorderSide(color: Color(0xFF8D6E63)),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () =>
                                viewModel.reviewApplicationModal(context),
                            icon: Icon(
                              isDonorOwner
                                  ? Icons.rate_review
                                  : Icons.assignment_outlined,
                              size: 14,
                            ),
                            label: const Text(
                              'View Application',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF5D1F00),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            locator<NavigationService>().pushNamedAndRemoveUntil(
                              Routes.home,
                              args: TransitionType.slideLeft,
                            );
                          },
                          icon: const Icon(Icons.pets, size: 14),
                          label: const Text(
                            'Browse Similar Pets',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(MessageModel message, bool isSender) {
    final bubbleColor = isSender ? darkBrown : lightBrown;
    final textColor = isSender ? Colors.white : Colors.black87;
    final alignment =
        isSender ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final radius = isSender
        ? const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(16),
          )
        : const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomRight: Radius.circular(16),
          );

    final viewModel = Provider.of<MessageViewModel>(scaffoldKey.currentContext!,
        listen: false);
    final isSelected = viewModel.selectedMessage == message;

    return GestureDetector(
      onLongPress: () {
        if (isSender) {
          viewModel.selectMessage(message);
        }
      },
      child: Column(
        crossAxisAlignment: alignment,
        children: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            alignment: isSender ? Alignment.centerRight : Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: alignment,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  constraints: const BoxConstraints(maxWidth: 280),
                  decoration: BoxDecoration(
                    color: bubbleColor,
                    borderRadius: radius,
                  ),
                  child: Text(
                    message.content ?? '',
                    style: TextStyle(color: textColor, fontSize: 15),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatTimestamp(message.timestamp),
                  style: TextStyle(color: softGrey, fontSize: 11),
                ),
                if (isSelected)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit, size: 20),
                        onPressed: () {
                          showEditMessageDialog(
                            message: message,
                            viewModel: viewModel,
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, size: 20),
                        onPressed: () async {
                          viewModel.selectMessage(null);
                          await viewModel.deleteMessage(message);
                          await viewModel.getMessages(viewModel.receiverId!);
                        },
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> showEditMessageDialog({
    required MessageModel message,
    required MessageViewModel viewModel,
  }) async {
    NavigationService navigationService = locator<NavigationService>();
    final BuildContext context = navigationService.navigatorKey.currentContext!;
    final controller = TextEditingController(text: message.content ?? '');

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          backgroundColor: const Color(0xFFFAF3E0),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.6,
            ),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(25),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Title
                    Row(
                      children: [
                        const Icon(Icons.edit, color: Color(0xFF3E2723)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Edit Message',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF3E2723),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // TextField
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFBCAAA4)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        child: TextFormField(
                          controller: controller,
                          maxLines: null,
                          style: const TextStyle(fontSize: 16),
                          decoration: const InputDecoration.collapsed(
                            hintText: "Type your new message...",
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        CustomButton(
                          height: 45,
                          text: "Cancel",
                          onTap: () {
                            navigationService.popDialog(result: null);
                          },
                          backgroundcolor: const Color(0xFFBCAAA4),
                          fontcolor: Colors.white,
                        ),
                        const SizedBox(width: 12),
                        CustomButton(
                          height: 45,
                          text: "Update",
                          onTap: () async {
                            final updatedText = controller.text.trim();
                            if (updatedText.isNotEmpty) {
                              message.content = updatedText;
                              viewModel.updateMessage(message);
                              viewModel.selectMessage(null);
                              navigationService.popDialog(result: null);
                              await viewModel
                                  .getMessages(viewModel.receiverId!);
                            }
                          },
                          backgroundcolor: const Color(0xFFFF6F00),
                          fontcolor: Colors.white,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputBar(BuildContext context) {
    return Consumer<MessageViewModel>(
      builder: (context, viewModel, _) {
        if (viewModel.isChatLockedForAdoption) {
          return Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF3ECE7),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFD7CCC8)),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_outline, size: 16, color: Color(0xFF5D4037)),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'This pet has been adopted. Conversation is closed.',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF5D4037),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 5,
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    focusNode: _focusNode,
                    enabled: true,
                    readOnly: false,
                    maxLines: null, // allow multi‑line input
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    decoration: const InputDecoration(
                      hintText: "Type your message...",
                      border: InputBorder.none,
                    ),
                  ),
                ),
                Selector<MessageViewModel, bool>(
                  selector: (_, vm) => vm.sendingMessage,
                  builder: (context, sendingMessage, _) => IconButton(
                    icon: const Icon(Icons.send,
                        color: Color.fromARGB(255, 55, 20, 7)),
                    tooltip: 'Send message',
                    onPressed: sendingMessage ? null : _sendCurrentMessage,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatTimestamp(DateTime? timestamp) {
    if (timestamp == null) return '';
    return DateFormat('hh:mm a').format(timestamp.toLocal());
  }
}
