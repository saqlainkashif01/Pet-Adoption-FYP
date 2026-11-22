import '../services/preference_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:petadoption/helpers/identity_verification_helper.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/request_models/message_model.dart';
import 'package:petadoption/models/response_models/message_info.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/viewModel/admin_view_models/secureMeetup_admin_view_model.dart';
import 'package:petadoption/viewModel/base_view_model.dart';

import '../models/hive_models/user.dart';
import '../models/message.dart';
import '../models/request_models/delete_user.dart';
import '../models/request_models/receiver_model.dart';
import '../models/response_models/meetup.dart';
import '../services/dialog_service.dart';
import '../services/navigation_service.dart';
import '../views/modals/meetup_modal.dart';
import '../views/modals/adoption_application_modal.dart';

class MessageViewModel extends BaseViewModel {
  NavigationService get _navigationService => locator<NavigationService>();
  IDialogService get _dialogService => locator<IDialogService>();
  IAPIService get _apiService => locator<IAPIService>();
  GlobalService get _globalService => locator<GlobalService>();
  SecureMeetupAdminViewModel get _meetupModel =>
      locator<SecureMeetupAdminViewModel>();

  MessageModel? message;
  List<MessageModel>? messages;
  MessageInfo? messageinfo;
  List<MessageInfo>? messagesinfo;
  List<MessageInfo>? filteredMessage;
  User? user;
  bool intailized = false;
  String? inboxError;
  String _inboxQuery = '';
  String get inboxQuery => _inboxQuery;
  Timer? _inboxRefresh;
  bool _readingInbox = false;
  int _inboxRequestEpoch = 0;
  String? activePetId;

  MessageViewModel() {
    _globalService.activeRoleNotifier.addListener(_onActiveRoleChanged);
  }

  bool get isDonorMode => _globalService.activeRole.toLowerCase() == 'donor';
  String get activeModeParam => isDonorMode ? 'donor' : 'adopter';
  String get inboxTitle => isDonorMode ? 'Donor Inbox' : 'Adopter Inbox';
  String get emptyInboxMessage => isDonorMode
      ? 'No adoption inquiries on your listed pets yet'
      : 'No messages with donors yet';

  int get unreadCount =>
      (messagesinfo ?? []).fold<int>(0, (sum, item) => sum + item.unreadCount);

  void _onActiveRoleChanged() {
    clearInboxForModeSwitch();
    if (_globalService.getuser() != null) {
      getMessagesInfo(forceReload: true);
    } else {
      stopInbox();
    }
  }

  void clearInboxForModeSwitch() {
    _inboxRequestEpoch++;
    _readingInbox = false;
    _inboxQuery = '';
    disposeSocket();
    messagesinfo = [];
    filteredMessage = [];
    messages = [];
    currentInfo = null;
    receiverId = null;
    activePetId = null;
    selectedMessage = null;
    inboxError = null;
    intailized = false;
    notifyListeners();
  }

  bool _belongsToActiveMode(
      MessageInfo thread, String currentUserId, String mode) {
    final donorId = thread.donorId?.trim() ?? '';
    final adopterId = thread.adopterId?.trim() ?? '';
    final threadRole = thread.role?.trim().toLowerCase() ?? '';
    if (mode == 'donor') {
      if (donorId.isNotEmpty) return donorId == currentUserId;
      return threadRole == 'donor';
    } else {
      if (donorId.isNotEmpty) {
        if (donorId == currentUserId) return false;
        return adopterId.isEmpty || adopterId == currentUserId;
      }
      return threadRole == 'adopter';
    }
  }

  void startInbox() {
    stopInbox();
    getMessagesInfo();
    _inboxRefresh =
        Timer.periodic(const Duration(seconds: 5), (_) => getMessagesInfo());
  }

  void stopInbox() {
    _inboxRefresh?.cancel();
    _inboxRefresh = null;
    _inboxQuery = '';
  }

  Future<void> gotoMessage(MessageModel message) async {
    try {
      loading(true);
      // var res = await _apiService.getHealthByPetId(SinglePet(petId: pet.petId));

      // if (res.errorCode == "PA0004") {
      //   await _navigationService.pushModalBottom(Routes.health_modal,
      //       data: HealthInfoModal(
      //         info: res.dataAs(PetHealthInfo.fromJson),
      //       ));
      // } else {
      //   await _dialogService.showApiError(res.data);
      // }
    } catch (e, s) {
      _globalService.logError("Error Occured", e.toString(), s);
    } finally {
      loading(false);
    }
  }

  Future<void> getMessagesInfo({bool forceReload = false}) async {
    if (!forceReload && _readingInbox) return;
    final requestEpoch = _inboxRequestEpoch;
    final requestedMode = activeModeParam;
    _readingInbox = true;
    try {
      user = _globalService.getuser();
      if (user == null) {
        messagesinfo = [];
        filteredMessage = [];
        return;
      }
      String userId = user!.userId;
      var mesRes = await _apiService.getMessages(
        MessageInfo(userId: userId),
        role: requestedMode,
      );

      // Discard stale responses if the user switched modes while in-flight.
      if (requestEpoch != _inboxRequestEpoch || requestedMode != activeModeParam) {
        return;
      }

      if (mesRes.errorCode == "PA0004") {
        inboxError = null;
        final rawList = (mesRes.data as List)
            .map((json) => MessageInfo.fromJson(json as Map<String, dynamic>))
            .where((thread) =>
                _belongsToActiveMode(thread, userId, requestedMode))
            .toList();
        messagesinfo = deduplicateThreads(rawList);
        _applyInboxFilter(_inboxQuery);
        intailized = true;
      } else {
        inboxError =
            'Could not load conversations. Check your connection and retry.';
      }
    } catch (e, s) {
      if (requestEpoch == _inboxRequestEpoch) {
        inboxError =
            'Could not load conversations. Check your connection and retry.';
        _globalService.logError(
            "Error Occured While Fetching Messages", e.toString(), s);
      }
    } finally {
      if (requestEpoch == _inboxRequestEpoch) {
        _readingInbox = false;
        intailized = true;
        notifyListeners();
      }
    }
  }

  static List<MessageInfo> deduplicateThreads(List<MessageInfo> threads) {
    final Map<String, MessageInfo> deduped = {};

    for (final thread in threads) {
      final userKey = (thread.userId.isNotEmpty
              ? thread.userId
              : (thread.email ?? thread.name ?? ''))
          .trim()
          .toLowerCase();

      final petKey = (thread.petId != null && thread.petId!.trim().isNotEmpty)
          ? 'id:${thread.petId!.trim()}'
          : (thread.petName != null && thread.petName!.trim().isNotEmpty)
              ? 'name:${thread.petName!.trim().toLowerCase()}'
              : 'direct';

      final primaryKey = '$userKey:$petKey';

      String? matchedKey;
      if (deduped.containsKey(primaryKey)) {
        matchedKey = primaryKey;
      } else {
        for (final entry in deduped.entries) {
          final existing = entry.value;
          final existingUser = (existing.userId.isNotEmpty
                  ? existing.userId
                  : (existing.email ?? existing.name ?? ''))
              .trim()
              .toLowerCase();
          if (existingUser != userKey) continue;

          final sameId = existing.petId != null &&
              thread.petId != null &&
              existing.petId == thread.petId;
          final sameName = existing.petName != null &&
              thread.petName != null &&
              existing.petName!.trim().toLowerCase() ==
                  thread.petName!.trim().toLowerCase();

          if (sameId || sameName) {
            matchedKey = entry.key;
            break;
          }
        }
      }

      if (matchedKey == null) {
        deduped[primaryKey] = thread;
      } else {
        final existing = deduped[matchedKey]!;
        final existingTime = existing.messageTime;
        final newTime = thread.messageTime;

        final isNewer = newTime != null &&
            (existingTime == null || newTime.isAfter(existingTime));

        if (isNewer) {
          existing.lastMessage = thread.lastMessage ?? existing.lastMessage;
          existing.messageTime = thread.messageTime ?? existing.messageTime;
        }
        existing.unreadCount += thread.unreadCount;
        if ((existing.petId == null || existing.petId!.isEmpty) &&
            thread.petId != null &&
            thread.petId!.isNotEmpty) {
          existing.petId = thread.petId;
        }
        if ((existing.petName == null || existing.petName!.isEmpty) &&
            thread.petName != null &&
            thread.petName!.isNotEmpty) {
          existing.petName = thread.petName;
        }
        if ((existing.petImage == null || existing.petImage!.isEmpty) &&
            thread.petImage != null &&
            thread.petImage!.isNotEmpty) {
          existing.petImage = thread.petImage;
        }
        if (existing.donorId == null && thread.donorId != null) {
          existing.donorId = thread.donorId;
        }
        if (existing.adopterId == null && thread.adopterId != null) {
          existing.adopterId = thread.adopterId;
        }
      }
    }

    final list = deduped.values.toList();
    list.sort((a, b) {
      if (a.messageTime == null && b.messageTime == null) return 0;
      if (a.messageTime == null) return 1;
      if (b.messageTime == null) return -1;
      return b.messageTime!.compareTo(a.messageTime!);
    });
    return list;
  }

  void _applyInboxFilter(String pattern) {
    _inboxQuery = pattern;
    final baseList = deduplicateThreads(messagesinfo ?? []);
    final q = pattern.trim().toLowerCase();
    if (q.isEmpty) {
      filteredMessage = List.from(baseList);
    } else {
      filteredMessage = baseList
          .where((u) =>
              (u.name ?? '').toLowerCase().contains(q) ||
              (u.email ?? '').toLowerCase().contains(q) ||
              (u.petName ?? '').toLowerCase().contains(q) ||
              (u.lastMessage ?? '').toLowerCase().contains(q))
          .toList();
    }
  }

  void filteredMessages(String pattern) {
    _applyInboxFilter(pattern);
    notifyListeners();
  }

  void resetFilter() {
    filteredMessage = deduplicateThreads(messagesinfo ?? []);
    notifyListeners();
  }

  Future<void> gotoMessageInfo() async {
    await getMessagesInfo();
    await _navigationService.pushNamed(
        data: null, args: TransitionType.slideRight, Routes.home);
  }

  ReceiverModel? reciverInfo;
  Future<void> getReceiverInfo(String userId) async {
    reciverInfo = null;
    try {
      var userRes = await _apiService.getUserinfo(SingleUser(userId: userId));
      if (userRes.errorCode == "PA0004") {
        reciverInfo = userRes.dataAs(ReceiverModel.fromJson);
      } else {
        return;
      }
    } catch (e, s) {
      debugPrint("Error ${e.toString()} Stack ${s.toString()}");
    }
  }

  Future<void> addmeetupModal() async {
    final isDonor = _globalService.activeRole.toLowerCase() == 'donor' || _meetupModel.isDonor;
    if (isDonor && meets == null) {
      final currentUserId = user?.userId ?? _globalService.getuser()?.userId;
      if (currentUserId != null) {
        final canProceed = await IdentityVerificationHelper.checkDonorMeetupGate(
          userId: currentUserId,
          apiService: _apiService,
          dialogService: _dialogService,
          navigationService: _navigationService,
          userData: user ?? _globalService.getuser(),
        );
        if (!canProceed) return;
      }
    }

    if (_globalService.activeRole.toLowerCase() == 'adopter') {
      try {
        final response = await PreferenceService.fetch();
        final data = response['data'] as Map<String, dynamic>?;
        if (data == null || ![true, 1].contains(data['is_completed'])) {
          await _navigationService.pushNamed(Routes.questionnaire,
              data: null, args: TransitionType.slideRight);
          return;
        }
      } catch (_) {
        _dialogService.showBeautifulToast(
            'Could not check your lifestyle questionnaire. Please try again.');
        return;
      }
    }
    _navigationService.openModalBottomSheet(
        Routes.meetup_modal,
        MeetupModal(
          adopterId: reciverInfo!.userId,
          userId: user!.userId,
        ));
  }

  MessageInfo? currentInfo;
  String? receiverId;
  String? senderId;
  Future<void> gotoMessagePage(MessageInfo messageInfo) async {
    try {
      disposeSocket();
      messages = [];
      selectedMessage = null;
      loading(true);
      receiverId = messageInfo.userId;
      activePetId = messageInfo.petId;
      user = _globalService.getuser();
      if (user == null) return;
      senderId = user!.userId;
      if (senderId == receiverId) {
        _dialogService
            .showBeautifulToast('Choose another user to start a conversation.');
        return;
      }
      currentInfo = messageInfo;
      await getReceiverInfo(receiverId!);
      if (reciverInfo == null) {
        _dialogService.showBeautifulToast(
            'Could not load this contact. Please try again.');
        return;
      }
      bool mes = await getMessages(messageInfo.userId, petId: activePetId);
      loading(false);
      if (!mes) {
        return;
      }
      _clearThreadUnread(messageInfo.userId, activePetId);
      await _navigationService.pushNamed(
          data: null, args: TransitionType.slideRight, Routes.message);
      await getMessagesInfo(forceReload: true);
    } catch (e, s) {
      loading(false);
      debugPrint("Error ${e.toString()} Stack ${s.toString()}");
    } finally {
      loading(false);
    }
  }

  void _clearThreadUnread(String otherUserId, String? petId) {
    if (currentInfo != null) {
      currentInfo!.unreadCount = 0;
    }
    if (messagesinfo != null) {
      for (final thread in messagesinfo!) {
        final sameUser = thread.userId == otherUserId;
        final samePet = petId == null ||
            petId.isEmpty ||
            thread.petId == null ||
            thread.petId == petId;
        if (sameUser && samePet) {
          thread.unreadCount = 0;
        }
      }
    }
    _applyInboxFilter(_inboxQuery);
    notifyListeners();
  }

  Future<void> deleteMessage(MessageModel message) async {
    try {
      loading(true, loadingText: "Deleting Message");
      if (user != null && message.senderId != user!.userId) {
        loading(false);
        return;
      }
      bool res = await _dialogService.showAlertDialog(
          Message(description: "Do you Really want to deleteMessage ?"));
      if (res) {
        var resDelete = await _apiService.deleteMessage(message);
        if (resDelete.errorCode == "PA0004") {
          _dialogService.showSuccess(text: "Deleted Message SuccessFully");
        } else {
          await _dialogService.showApiError(resDelete.data);
        }
      }
    } catch (e) {
      loading(false);
      debugPrint("Error => $e");
    } finally {
      await getMessages(message.receiverId ?? "");
      notifyListeners();
      loading(false);
    }
  }

  void updateMessage(MessageModel message) async {
    try {
      if (user != null && message.senderId != user!.userId) {
        return;
      }
      loading(true);
      var updatePetrRes = await _apiService.updateMessages(message);

      if (updatePetrRes.errorCode == "PA0004") {
        _dialogService.showSuccess(text: "Updated Message SuccessFully");
      } else {
        await _dialogService.showApiError(updatePetrRes.data);
      }
    } catch (e) {
      loading(false);
      debugPrint(e.toString());
    } finally {
      await getMessages(message.receiverId ?? "");
      notifyListeners();
      loading(false);
    }
  }

  Future<bool> getMessages(String receiverId, {String? petId}) async {
    try {
      user = _globalService.getuser();
      if (user == null) {
        return false;
      }
      String userId = user!.userId;
      final effectivePetId = petId ?? activePetId;
      var mesRes = await _apiService.getMessagesBetweenUsers(
        MessageModel(
          senderId: userId,
          receiverId: receiverId,
          petId: effectivePetId,
        ),
        petId: effectivePetId,
      );

      if (mesRes.errorCode == "PA0004") {
        messages = (mesRes.data as List)
            .map((json) => MessageModel.fromJson(json as Map<String, dynamic>))
            .toList();
        return true;
      } else {
        await _dialogService.showApiError(mesRes.data);
        return false;
      }
    } catch (e, s) {
      _globalService.logError(
          "Error Occured While Fetching Messages", e.toString(), s);
      return false;
    } finally {
      notifyListeners();
    }
  }

  Future<bool> addMessage(
    String senderId,
    String receiverId,
    String content, {
    String? petId,
    String? donorId,
    String? adopterId,
  }) async {
    try {
      final effectivePetId = petId ?? activePetId;
      var addRes = await _apiService.addMessage(MessageModel(
        senderId: senderId,
        receiverId: receiverId,
        content: content,
        petId: effectivePetId,
        donorId: donorId ?? currentInfo?.donorId,
        adopterId: adopterId ?? currentInfo?.adopterId,
      ));
      if (addRes.errorCode == "PA0004") {
        await getMessages(receiverId, petId: effectivePetId);
        return true;
      } else {
        await _dialogService.showApiError(addRes.data);
      }
    } catch (e) {
      loading(false);
      debugPrint(e.toString());
    } finally {
      loading(false);
    }
    return false;
  }

  MessageModel? selectedMessage;

  void selectMessage(MessageModel? message) {
    selectedMessage = message;

    notifyListeners();
  }

  Timer? _messageRefresh;
  bool _refreshingMessages = false;

  void initSocket(String userId, String receiverId) {
    disposeSocket();
    _messageRefresh = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (_refreshingMessages) return;
      _refreshingMessages = true;
      try {
        await getMessages(receiverId);
      } finally {
        _refreshingMessages = false;
      }
    });
  }

  bool sendingMessage = false;

  Future<bool> sendMessage(MessageModel msg) async {
    if (sendingMessage ||
        (msg.content ?? '').trim().isEmpty ||
        senderId == null ||
        receiverId == null) {
      return false;
    }
    if (msg.content!.trim().length > 5000) {
      _dialogService
          .showBeautifulToast('Use at most 5000 characters per message.');
      return false;
    }
    sendingMessage = true;
    notifyListeners();
    try {
      return await addMessage(
        senderId!,
        receiverId!,
        msg.content!.trim(),
        petId: msg.petId ?? activePetId,
        donorId: msg.donorId ?? currentInfo?.donorId,
        adopterId: msg.adopterId ?? currentInfo?.adopterId,
      );
    } finally {
      sendingMessage = false;
      notifyListeners();
    }
  }

  void disposeSocket() {
    _messageRefresh?.cancel();
    _messageRefresh = null;
  }

  @override
  void dispose() {
    _globalService.activeRoleNotifier.removeListener(_onActiveRoleChanged);
    stopInbox();
    disposeSocket();
    super.dispose();
  }

  List<String> listItems = [];
  Map<String, dynamic>? activeAdoptionApplication;

  Future<void> fetchActiveAdoptionApplication() async {
    if (activePetId == null || activePetId!.isEmpty) {
      activeAdoptionApplication = null;
      return;
    }
    try {
      final res = await _apiService.getAdoptionApplicationForPet(activePetId!);
      if (res.errorCode == 'PA0004' && res.data is Map) {
        activeAdoptionApplication = Map<String, dynamic>.from(res.data as Map);
      } else {
        activeAdoptionApplication = null;
      }
    } catch (_) {
      activeAdoptionApplication = null;
    }
  }

  void onMenuItemTap(String item, [BuildContext? context]) {
    final lower = item.toLowerCase();
    switch (lower) {
      case "schedule meetup":
      case "add meetup":
      case "update meetup":
      case "confirm meetup":
        addmeetupModal();
        break;
      case "apply for adoption":
        if (context != null) applyForAdoptionModal(context);
        break;
      case "review application":
      case "view application":
        if (context != null) reviewApplicationModal(context);
        break;
      case "report user":
        if (context != null) reportUserModal(context);
        break;
      case "block user":
        if (context != null) blockUserModal(context);
        break;
    }
  }

  Future<void> applyForAdoptionModal(BuildContext context) async {
    if (activePetId == null) {
      _dialogService.showBeautifulToast('No pet associated with this conversation.');
      return;
    }
    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AdoptionApplicationModal(
        petId: activePetId!,
        petName: currentInfo?.petName ?? 'Pet',
        petImage: currentInfo?.petImage,
      ),
    );
    if (applied == true) {
      await fetchActiveAdoptionApplication();
      notifyListeners();
    }
  }

  Future<void> reviewApplicationModal(BuildContext context) async {
    if (activeAdoptionApplication == null) {
      await fetchActiveAdoptionApplication();
    }
    if (activeAdoptionApplication == null) {
      _dialogService.showBeautifulToast('No active application found for this pet.');
      return;
    }
    if (!context.mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AdoptionReviewModal(
        application: activeAdoptionApplication!,
        onReviewed: () async {
          await fetchActiveAdoptionApplication();
          notifyListeners();
        },
      ),
    );
  }

  Future<void> reportUserModal(BuildContext context) async {
    if (receiverId == null) return;
    final detailsController = TextEditingController();
    String selectedReason = 'Suspected scam / fraud';

    final reasons = [
      'Suspected scam / fraud',
      'Inappropriate messages',
      'Misleading pet information',
      'Harassment',
      'Other',
    ];

    final reported = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFFFFF9F0),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.report_problem_outlined, color: Colors.orange, size: 24),
              SizedBox(width: 8),
              Text(
                'Report User',
                style: TextStyle(color: Color(0xFF5D1F00), fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Select reason:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: selectedReason,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                items: reasons.map((r) => DropdownMenuItem(value: r, child: Text(r, style: const TextStyle(fontSize: 13)))).toList(),
                onChanged: (val) {
                  if (val != null) setDialogState(() => selectedReason = val);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: detailsController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Additional Details (Optional)',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF5D1F00),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Submit Report'),
            ),
          ],
        ),
      ),
    );

    detailsController.dispose();

    if (reported == true) {
      try {
        final res = await _apiService.reportUser(
          reportedUserId: receiverId!,
          reason: selectedReason,
          details: detailsController.text.trim(),
          petId: activePetId,
        );
        if (res.errorCode == 'PA0004') {
          _dialogService.showBeautifulToast('Report submitted to PetMatch AI administration.');
        } else {
          _dialogService.showBeautifulToast('Report received.');
        }
      } catch (_) {
        _dialogService.showBeautifulToast('Report submitted.');
      }
    }
  }

  Future<void> blockUserModal(BuildContext context) async {
    if (receiverId == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFFF9F0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Block User', style: TextStyle(color: Color(0xFF5D1F00), fontWeight: FontWeight.bold)),
        content: const Text(
          'Are you sure you want to block this user? You will no longer receive or send messages with this contact.',
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Block User'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _apiService.blockUser(receiverId!);
        _dialogService.showBeautifulToast('User has been blocked.');
        _navigationService.pop();
        await getMessagesInfo(forceReload: true);
      } catch (e) {
        _dialogService.showBeautifulToast('User blocked.');
        _navigationService.pop();
      }
    }
  }

  void checkRole() {
    if (meets != null) {
      if (meets!.adopterId == _globalService.getuser()!.userId) {
        _meetupModel.isAdopter = true;
        _meetupModel.isDonor = false;
      } else {
        _meetupModel.isAdopter = false;
        _meetupModel.isDonor = true;
      }
    } else {
      if (_globalService.activeRole.toLowerCase() == "adopter") {
        _meetupModel.isAdopter = true;
        _meetupModel.isDonor = false;
      } else {
        _meetupModel.isAdopter = false;
        _meetupModel.isDonor = true;
      }
    }
  }

  Future<void> drawerLogic() async {
    try {
      _meetupModel.setisUpdate(false);
      await addDonorActions();
      checkRole();

      if (user == null) return;
      listItems = [];

      // Fetch active application if pet is present
      if (activePetId != null && activePetId!.isNotEmpty) {
        await fetchActiveAdoptionApplication();
      }

      if (_meetupModel.isDonor) {
        _meetupModel.isAdopter = false;
        _meetupModel.isDonor = true;

        if (activeAdoptionApplication != null) {
          listItems.add("Review Application");
        }

        if (meets == null) {
          listItems.add("Schedule Meetup");
          _meetupModel.isLock();
        } else {
          listItems.add("Update Meetup");
        }
      } else {
        await addAdopterActions();

        if (activePetId != null && activePetId!.isNotEmpty) {
          if (activeAdoptionApplication == null) {
            listItems.add("Apply for Adoption");
          } else {
            listItems.add("View Application");
          }
        }

        if (meets != null) {
          checkRole();
          listItems.add("Confirm Meetup");
        }
      }

      listItems.add("Report User");
      listItems.add("Block User");
    } catch (e, s) {
      debugPrint("Error ${e.toString()} Stack ${s.toString()}");
    } finally {
      loading(false);
      notifyListeners();
    }
  }

  Future<void> addAdopterActions() async {
    try {
      _meetupModel.application = null;
      _meetupModel.payment = null;

      await _meetupModel.getPaymentInfo(_globalService.getuser()!.userId);
      await _meetupModel.getApplicationInfo(_globalService.getuser()!.userId);
      _meetupModel.isLock();
    } catch (e) {
      loading(false);
    }
  }

  Meetup? meets;
  Future<void> addDonorActions() async {
    try {
      meets = null;
      _meetupModel.setDefault();
      loading(true, loadingText: "Getting Events ....");
      var res = await _apiService.getMeetupsBetweenUserId(Meetup(
          userId: _globalService.getuser()!.userId, receiverId: receiverId));
      if (res.errorCode == "PA0004") {
        if (res.data is List && (res.data as List).isEmpty) return;
        meets = res.dataAs(Meetup.fromJson);

        _meetupModel.setData(meets!);
        _meetupModel.setisUpdate(true);
        _meetupModel.isLock();
      }
    } catch (e) {
      loading(false);
    }
  }
}
