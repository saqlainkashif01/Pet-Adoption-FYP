import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:petadoption/viewModel/message_view_model.dart';
import '../helpers/constants.dart';

class MessageInfo extends StatefulWidget {
  const MessageInfo({super.key});

  @override
  State<MessageInfo> createState() => _MessageInfoState();
}

class _MessageInfoState extends State<MessageInfo> {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  late final MessageViewModel _viewModel;
  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;

  final Color lightBrown = const Color(0xFFD7CCC8);
  final Color darkBrown = const Color(0xFF3E2723);
  final Color softGrey = Colors.grey;
  final Color cardBackground = Colors.white;

  @override
  void initState() {
    super.initState();
    _viewModel = context.read<MessageViewModel>();
    _searchController = TextEditingController();
    _searchFocusNode = FocusNode();
    _viewModel.addListener(_onViewModelChanged);
    _viewModel.startInbox();
  }

  void _onViewModelChanged() {
    if (!mounted) return;
    if (_viewModel.inboxQuery.isEmpty &&
        _searchController.text.isNotEmpty &&
        !_searchFocusNode.hasFocus) {
      _searchController.clear();
    }
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onViewModelChanged);
    _viewModel.stopInbox();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: scaffoldKey,
      resizeToAvoidBottomInset: true,
      backgroundColor: const Color(0xFFFAF3E0),
      body: SafeArea(
        child: Selector<MessageViewModel, bool>(
          selector: (_, vm) => vm.intailized,
          builder: (context, initialized, _) {
            if (!initialized) {
              return const Center(
                child: CupertinoActivityIndicator(
                  radius: 16,
                  color: Color(0xFF3E2723),
                ),
              );
            }
            return Column(
              children: [
                // Gradient AppBar with title & active inbox mode subtitle
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                  decoration: BoxDecoration(
                    gradient: appBarGradient,
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(30),
                      bottomRight: Radius.circular(30),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Messages',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Selector<MessageViewModel,
                          ({int unreadCount, String inboxTitle})>(
                        selector: (_, vm) => (
                          unreadCount: vm.unreadCount,
                          inboxTitle: vm.inboxTitle,
                        ),
                        builder: (context, headerData, _) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            headerData.unreadCount > 0
                                ? '${headerData.inboxTitle} • ${headerData.unreadCount} unread'
                                : headerData.inboxTitle,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                Selector<MessageViewModel, String?>(
                  selector: (_, vm) => vm.inboxError,
                  builder: (context, inboxError, _) {
                    if (inboxError == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        inboxError,
                        style: const TextStyle(color: Colors.redAccent),
                        textAlign: TextAlign.center,
                      ),
                    );
                  },
                ),
                TextButton.icon(
                  onPressed: () =>
                      _viewModel.getMessagesInfo(forceReload: true),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh conversations'),
                ),
                // Search bar (isolated from polling and typing rebuilds)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: _searchController,
                    focusNode: _searchFocusNode,
                    enabled: true,
                    readOnly: false,
                    onChanged: (val) => _viewModel.filteredMessages(val),
                    decoration: InputDecoration(
                      prefixIcon:
                          Icon(Icons.search, color: darkBrown, size: 20),
                      suffixIcon: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _searchController,
                        builder: (context, value, _) => value.text.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.clear,
                                    color: darkBrown, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  _viewModel.filteredMessages('');
                                },
                              )
                            : const SizedBox.shrink(),
                      ),
                      hintText: 'Search conversations...',
                      hintStyle: const TextStyle(color: Colors.black45),
                      filled: true,
                      fillColor: lightBrown.withValues(alpha: 0.4),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // Message list (rebuilt on polling/filter updates)
                Expanded(
                  child: Consumer<MessageViewModel>(
                    builder: (context, viewModel, _) {
                      final emptyText = viewModel.inboxQuery.trim().isNotEmpty
                          ? 'No matching conversations found.'
                          : viewModel.emptyInboxMessage;
                      final displayMessages =
                          MessageViewModel.deduplicateThreads(
                              viewModel.filteredMessage ?? []);
                      if (displayMessages.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.chat_bubble_outline,
                                  size: 48,
                                  color: darkBrown.withValues(alpha: 0.4),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  emptyText,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: darkBrown.withValues(alpha: 0.75),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      return ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: displayMessages.length,
                        itemBuilder: (context, index) {
                          final msg = displayMessages[index];
                          return InkWell(
                            key: ValueKey(
                                'thread_${msg.userId}_${msg.petId ?? msg.petName ?? "direct"}'),
                            onTap: () => viewModel.gotoMessagePage(msg),
                            child: MessageCard(
                              email: msg.name ?? msg.email ?? 'User',
                              isOnline: msg.lastMessage == 'Online',
                              lastSeen: msg.messageTime,
                              profileImage: msg.profileImage,
                              isVerified: msg.isVerified ?? false,
                              lastMessage: msg.lastMessage,
                              petName: msg.petName,
                              unreadCount: msg.unreadCount,
                              onDelete: () async {
                                final confirmed =
                                    await showDeleteChatConfirmationDialog(
                                        context);
                                if (!confirmed || !context.mounted) return;
                                final deleted =
                                    await viewModel.deleteConversation(
                                  otherUserId: msg.userId,
                                  petId: msg.petId,
                                  petName: msg.petName,
                                );
                                if (deleted && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Chat deleted'),
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                }
                              },
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Future<bool> showDeleteChatConfirmationDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFFFDF6EC),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text(
        'Delete this chat?',
        style: TextStyle(
          color: Color(0xFF3E2723),
          fontWeight: FontWeight.bold,
          fontSize: 18,
        ),
      ),
      content: const Text(
        'This conversation will be removed from your inbox.',
        style: TextStyle(
          color: Color(0xFF5D4037),
          fontSize: 14,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text(
            'Cancel',
            style: TextStyle(
              color: Color(0xFF5D4037),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.red.shade600,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text(
            'Delete',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
  return result == true;
}

class MessageCard extends StatelessWidget {
  final String email;
  final bool isOnline;
  final DateTime? lastSeen;
  final String? profileImage;
  final bool isVerified;
  final String? lastMessage;
  final String? petName;
  final int unreadCount;
  final VoidCallback? onDelete;

  const MessageCard({
    super.key,
    required this.email,
    required this.isOnline,
    required this.lastSeen,
    required this.profileImage,
    required this.isVerified,
    this.lastMessage,
    this.petName,
    this.unreadCount = 0,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    const lightBrown = Color(0xFFD7CCC8);
    const darkBrown = Color(0xFF3E2723);
    const softGrey = Colors.grey;
    const cardBackground = Colors.white;
    final hasUnread = unreadCount > 0;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: hasUnread ? const Color(0xFFE65100) : const Color(0xFFBCAAA4),
          width: hasUnread ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: lightBrown.withValues(alpha: 0.3),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Stack(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: lightBrown,
                ),
                clipBehavior: Clip.antiAlias,
                child: profileImage != null && profileImage!.isNotEmpty
                    ? ClipOval(
                        child: AppNetworkImage(
                          imageUrl: profileImage!,
                          fit: BoxFit.cover,
                          errorWidget: (context, url, error) => const Center(
                            child: Icon(Icons.person, color: darkBrown),
                          ),
                          placeholder: (context, url) => const Center(
                            child: CupertinoActivityIndicator(
                              radius: 14,
                              color: Color(0xFF3E2723),
                            ),
                          ),
                        ),
                      )
                    : const Center(
                        child: Icon(Icons.person, color: darkBrown),
                      ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: isOnline ? Colors.green : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        email,
                        style: const TextStyle(
                          color: darkBrown,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    if (isVerified)
                      const Icon(Icons.verified, size: 16, color: Colors.blue),
                    if (petName != null && petName!.trim().isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAF3E0),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: const Color(0xFFBCAAA4), width: 0.8),
                        ),
                        child: Text(
                          petName!,
                          style: const TextStyle(
                            fontSize: 11,
                            color: darkBrown,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                if (lastMessage != null && lastMessage!.trim().isNotEmpty)
                  Text(
                    lastMessage!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: hasUnread ? darkBrown : Colors.black87,
                      fontWeight:
                          hasUnread ? FontWeight.w600 : FontWeight.normal,
                      fontSize: 13,
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  isOnline
                      ? 'Online'
                      : 'Last seen ${_formatLastSeen(lastSeen)}',
                  style: const TextStyle(color: softGrey, fontSize: 12),
                ),
              ],
            ),
          ),
          if (hasUnread) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFE65100),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                unreadCount > 99 ? '99+' : '$unreadCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
          if (onDelete != null) ...[
            const SizedBox(width: 8),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onDelete,
                borderRadius: BorderRadius.circular(8),
                child: Ink(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.red.shade600,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.delete_outline,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatLastSeen(DateTime? time) {
    if (time == null) return 'unknown';
    final now = DateTime.now();
    final diff = now.difference(time);

    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} minute(s) ago';
    if (diff.inHours < 24) return '${diff.inHours} hour(s) ago';
    return '${diff.inDays} day(s) ago';
  }
}
