import 'dart:ui';

import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:petadoption/models/request_models/message_model.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../custom_widgets/custom_button.dart';
import '../helpers/locator.dart';
import '../services/navigation_service.dart';
import '../viewModel/message_view_model.dart'; // adjust path
import '../custom_widgets/stateful_wrapper.dart';

class MessagePage extends StatefulWidget {
  const MessagePage({super.key});
  @override
  State<MessagePage> createState() => _MessagePageState();
}

class _MessagePageState extends State<MessagePage> {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _messageController = TextEditingController();
  final _focusNode = FocusNode();
  @override
  void dispose() {
    _messageController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  final Color lightBrown = const Color(0xFFD7CCC8);
  final Color darkBrown = const Color(0xFF5D4037);
  final Color softGrey = const Color(0xFF757575);
  final Color pageBackground = const Color(0xFFFDF6EC);

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<MessageViewModel>();

    return StatefulWrapper(
      onInit: () {
        if (viewModel.senderId != null && viewModel.receiverId != null) {
          viewModel.initSocket(viewModel.senderId!, viewModel.receiverId!);
        }
        if (viewModel.activePetId != null &&
            viewModel.activePetId!.trim().isNotEmpty) {
          viewModel.fetchActiveAdoptionApplication();
        }
      },
      onDispose: () {
        viewModel.disposeSocket();
      },
      child: Scaffold(
        key: scaffoldKey,
        backgroundColor: pageBackground,

        // 🔥 Drawer added here
        endDrawer: Drawer(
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
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.all(12),
                      padding: const EdgeInsets.symmetric(
                          vertical: 16, horizontal: 20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFF3D1B00).withValues(alpha: 0.6),
                            Color(0xFFFF7700).withValues(alpha: 0.4),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: Colors.orangeAccent.withValues(alpha: 0.4)),
                      ),
                      child: const Center(
                        child: Text(
                          'Active Events',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: viewModel.listItems.isNotEmpty
                      ? ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          itemCount: viewModel.listItems.length,
                          itemBuilder: (context, index) => AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              color: Color(0xFF4A2C18).withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  blurRadius: 6,
                                  offset: const Offset(2, 4),
                                ),
                              ],
                            ),
                            child: ListTile(
                              title: Text(
                                viewModel.listItems[index],
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                  vertical: 8, horizontal: 16),
                              onTap: () {
                                Navigator.of(context).pop();
                                viewModel.onMenuItemTap(
                                    viewModel.listItems[index], context);
                              },
                              hoverColor: Colors.orange.withValues(alpha: 0.1),
                              splashColor: Colors.orange.withValues(alpha: 0.2),
                            ),
                          ),
                        )
                      : const Center(
                          child: Text(
                            "No Events Scheduled",
                            style: TextStyle(
                              color: Colors.orangeAccent,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),

        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(context, viewModel),
              if (viewModel.activePetId != null &&
                  viewModel.activePetId!.trim().isNotEmpty)
                _buildPetActionBar(context, viewModel),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: viewModel.messages?.length ?? 0,
                  itemBuilder: (context, index) {
                    final message =
                        viewModel.messages!.reversed.toList()[index];
                    final isSender = message.senderId == viewModel.user!.userId;
                    return _buildMessageBubble(message, isSender);
                  },
                ),
              ),
              _buildInputBar(context, viewModel),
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
          const SizedBox(width: 12),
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

  Widget _buildPetActionBar(BuildContext context, MessageViewModel viewModel) {
    final petName = viewModel.currentInfo?.petName ?? 'Pet';
    final petImage = viewModel.currentInfo?.petImage;
    final app = viewModel.activeAdoptionApplication;
    final isDonor = viewModel.isDonorMode;

    String actionText = 'Apply for Adoption';
    IconData actionIcon = Icons.pets;
    VoidCallback? onAction;

    if (isDonor) {
      if (app != null) {
        actionText = 'Review Application';
        actionIcon = Icons.rate_review;
        onAction = () => viewModel.reviewApplicationModal(context);
      } else {
        actionText = 'Awaiting Application';
        actionIcon = Icons.hourglass_top;
        onAction = null;
      }
    } else {
      if (app == null) {
        actionText = 'Apply for Adoption';
        actionIcon = Icons.pets;
        onAction = () => viewModel.applyForAdoptionModal(context);
      } else {
        actionText = 'View Application';
        actionIcon = Icons.assignment_outlined;
        onAction = () => viewModel.reviewApplicationModal(context);
      }
    }

    Color statusColor = const Color(0xFFFF7700);
    String statusLabel = 'In Discussion';
    if (app != null) {
      statusLabel = app['status']?.toString() ?? 'In Discussion';
      final s = statusLabel.toLowerCase();
      if (s.contains('approved')) {
        statusColor = Colors.green.shade700;
      } else if (s.contains('pending')) {
        statusColor = const Color(0xFFD97706);
      } else if (s.contains('rejected')) {
        statusColor = Colors.red.shade700;
      } else if (s.contains('completed')) {
        statusColor = const Color(0xFF5D1F00);
      }
    }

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
      child: Row(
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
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
          const SizedBox(width: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: onAction != null
                  ? const Color(0xFF5D1F00)
                  : Colors.grey.shade400,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: onAction,
            icon: Icon(actionIcon, size: 14),
            label: Text(
              actionText,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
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

  Widget _buildInputBar(BuildContext context, MessageViewModel viewModel) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 5,
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: RawKeyboardListener(
                focusNode: _focusNode, // <- listener’s node
                autofocus: true, // grab focus when the page opens
                onKey: (RawKeyEvent event) async {
                  if (event is RawKeyDownEvent) {
                    final isEnter =
                        event.logicalKey == LogicalKeyboardKey.enter;
                    final isShiftPressed = event.isShiftPressed;

                    // Enter without Shift  ➜  send
                    if (isEnter && !isShiftPressed) {
                      final content = _messageController.text.trim();
                      if (content.isNotEmpty) {
                        final msg = MessageModel(
                          senderId: viewModel.senderId!,
                          receiverId: viewModel.receiverId!,
                          content: content,
                          timestamp: DateTime.now(),
                          petId: viewModel.activePetId,
                        );
                        if (await viewModel.sendMessage(msg)) {
                          if (_messageController.text.trim() == content) {
                            _messageController.clear();
                          }
                        }
                      }
                    }
                  }
                },

                // TextField gets its *own* internal FocusNode.
                child: TextField(
                  controller: _messageController,
                  maxLines: null, // allow multi‑line input
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  decoration: const InputDecoration(
                    hintText: "Type your message...",
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            IconButton(
              icon:
                  const Icon(Icons.send, color: Color.fromARGB(255, 55, 20, 7)),
              tooltip: 'Send message',
              onPressed: viewModel.sendingMessage
                  ? null
                  : () async {
                      final content = _messageController.text.trim();
                      if (content.isNotEmpty) {
                        final msg = MessageModel(
                          senderId: viewModel.senderId!,
                          receiverId: viewModel.receiverId!,
                          content: content,
                          timestamp: DateTime.now(),
                          petId: viewModel.activePetId,
                        );
                        if (await viewModel.sendMessage(msg)) {
                          if (_messageController.text.trim() == content) {
                            _messageController.clear();
                          }
                        }
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }

  String _formatTimestamp(DateTime? timestamp) {
    if (timestamp == null) return '';
    return DateFormat('hh:mm a').format(timestamp.toLocal());
  }
}
