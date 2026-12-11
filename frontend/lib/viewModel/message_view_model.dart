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
import '../models/request_models/single_pet.dart';
import '../models/response_models/meetup.dart';
import '../models/response_models/secure_meetup.dart';
import '../models/response_models/pet_response.dart';
import '../services/dialog_service.dart';
import '../services/navigation_service.dart';
import '../views/modals/meetup_modal.dart';
import '../views/modals/adoption_application_modal.dart';
import '../views/widgets/meetups_bottom_sheets.dart';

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
  PetResponse? activePet;

  MessageViewModel() {
    _globalService.activeRoleNotifier.addListener(_onActiveRoleChanged);
  }

  bool get isNgo =>
      _globalService.isNgoUser ||
      _globalService.activeRole.toLowerCase() == 'ngo' ||
      (_globalService.getuser()?.role ?? '').toLowerCase() == 'ngo';

  bool get isDonorMode => _globalService.activeRole.toLowerCase() == 'donor';
  String get activeModeParam =>
      isNgo ? 'ngo' : (isDonorMode ? 'donor' : 'adopter');
  String get inboxTitle => isNgo
      ? 'Shelter Inbox'
      : (isDonorMode ? 'Donor Inbox' : 'Adopter Inbox');
  String get emptyInboxMessage => isNgo
      ? 'No messages yet.'
      : (isDonorMode
          ? 'No adoption inquiries on your listed pets yet'
          : 'No messages with donors yet');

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
    activePet = null;
    selectedMessage = null;
    inboxError = null;
    intailized = false;
    notifyListeners();
  }

  bool _belongsToActiveMode(
      MessageInfo thread, String currentUserId, String mode) {
    if (isNgo || mode == 'ngo') {
      return true;
    }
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

  Future<void> openMeetupStatusSheet(BuildContext context) async {
    await showMeetupStatusSheet(
      context,
      meetup: meets,
      application: activeAdoptionApplication,
      isDonor: _meetupModel.isDonor && !_meetupModel.isAdopter,
      onUpdated: () async {
        await drawerLogic();
      },
    );
  }

  Future<void> openSecureMeetupHandover() async {
    final activeMeetup = meets;
    if (activeMeetup == null ||
        activeMeetup.meetupId == null ||
        activeMeetup.meetupId!.trim().isEmpty) {
      await addmeetupModal();
      return;
    }

    SecureMeetup secure = SecureMeetup(
      meetupId: activeMeetup.meetupId,
      approval: 'Pending',
      location: activeMeetup.location,
      latitude: activeMeetup.latitude,
      longitude: activeMeetup.longitude,
      time: activeMeetup.time,
    );

    try {
      final res = await _apiService.getSecureMeetupsByMeetupID(
          SecureMeetup(meetupId: activeMeetup.meetupId));
      if (res.errorCode == 'PA0004' && res.data is Map<String, dynamic>) {
        secure = SecureMeetup.fromJson(res.data as Map<String, dynamic>);
      }
    } catch (_) {}

    secure.meetupinfo = activeMeetup;
    secure.location ??= activeMeetup.location;
    secure.latitude ??= activeMeetup.latitude;
    secure.longitude ??= activeMeetup.longitude;
    secure.time ??= activeMeetup.time;

    await _meetupModel.gotoEditSecure(secure);
    await drawerLogic();
  }

  Future<void> addmeetupModal() async {
    final isDonor = _meetupModel.isDonor && !_meetupModel.isAdopter;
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

    if (_meetupModel.isAdopter && !isDonor) {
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
      activePet = null;
      user = _globalService.getuser();
      if (user == null) return;
      senderId = user!.userId;
      if (senderId == receiverId) {
        _dialogService
            .showBeautifulToast('Choose another user to start a conversation.');
        return;
      }
      currentInfo = messageInfo;
      if (activePetId != null && activePetId!.trim().isNotEmpty) {
        await fetchActivePet();
        await fetchActiveAdoptionApplication();
      }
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

  /// Deep-links directly to a specific chat conversation thread from notification metadata.
  /// Falls back to the Messages inbox list only if no matching thread can be opened.
  Future<bool> openChatThread({
    String? conversationId,
    String? chatId,
    String? referenceId,
    String? senderId,
    String? petId,
    String? senderName,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      // 1. Extract parameters from metadata if provided
      if (metadata != null) {
        conversationId ??= (metadata['conversation_id'] ??
                metadata['conversationId'] ??
                metadata['chat_id'] ??
                metadata['chatId'])
            ?.toString();
        senderId ??= (metadata['sender_id'] ??
                metadata['senderId'] ??
                metadata['user_id'] ??
                metadata['userId'])
            ?.toString();
        petId ??= (metadata['pet_id'] ?? metadata['petId'])?.toString();
        senderName ??= (metadata['sender_name'] ??
                metadata['senderName'] ??
                metadata['name'])
            ?.toString();
      }

      // If conversationId is of form "user1_user2_pet" or "user_pet", parse components
      if (conversationId != null && conversationId.isNotEmpty) {
        final parts = conversationId.split('_');
        if (parts.length >= 2) {
          final currentUser = _globalService.getuser();
          final currentUid = currentUser?.userId;
          if (parts[0] == currentUid) {
            senderId ??= parts[1];
          } else {
            senderId ??= parts[0];
          }
          if (parts.length >= 3 && (petId == null || petId.isEmpty)) {
            petId = parts.sublist(2).join('_');
          } else if (parts.length == 2 &&
              int.tryParse(parts[1]) != null &&
              senderId == parts[0]) {
            petId ??= parts[1];
          }
        }
      }

      // If referenceId is provided, fallback to petId
      if (referenceId != null && referenceId.isNotEmpty) {
        if (petId == null || petId.isEmpty) {
          petId = referenceId;
        }
      }

      // 2. Fetch conversations if not loaded yet
      if (messagesinfo == null || messagesinfo!.isEmpty) {
        await getMessagesInfo(forceReload: true);
      }

      MessageInfo? matched;

      // Match strategy A: match by senderId + petId
      if (senderId != null &&
          senderId.isNotEmpty &&
          petId != null &&
          petId.isNotEmpty) {
        matched = (messagesinfo ?? []).cast<MessageInfo?>().firstWhere(
          (t) =>
              t?.userId == senderId &&
              (t?.petId == petId ||
                  t?.petId == null ||
                  t?.petId!.isEmpty == true),
          orElse: () => null,
        );
      }

      // Match strategy B: match by senderId alone
      if (matched == null && senderId != null && senderId.isNotEmpty) {
        matched = (messagesinfo ?? []).cast<MessageInfo?>().firstWhere(
          (t) => t?.userId == senderId,
          orElse: () => null,
        );
      }

      // Match strategy C: match by conversationId in thread
      if (matched == null &&
          conversationId != null &&
          conversationId.isNotEmpty) {
        matched = (messagesinfo ?? []).cast<MessageInfo?>().firstWhere(
          (t) {
            if (t == null) return false;
            final key1 = '${t.userId}_${t.petId ?? ""}';
            final key2 = '${t.userId}_${t.petId ?? "direct"}';
            return conversationId == key1 ||
                conversationId == key2 ||
                conversationId == t.userId;
          },
          orElse: () => null,
        );
      }

      // Match strategy D: match by senderName (e.g. from title "New Message from Alice")
      if (matched == null &&
          senderName != null &&
          senderName.trim().isNotEmpty) {
        final cleanName = senderName.trim().toLowerCase();
        matched = (messagesinfo ?? []).cast<MessageInfo?>().firstWhere(
          (t) {
            if (t == null) return false;
            final n = (t.name ?? '').toLowerCase();
            final e = (t.email ?? '').toLowerCase();
            return n == cleanName ||
                n.contains(cleanName) ||
                cleanName.contains(n) ||
                e.contains(cleanName);
          },
          orElse: () => null,
        );
      }

      // Match strategy E: match by petId if referenceId or petId matched
      if (matched == null && petId != null && petId.isNotEmpty) {
        matched = (messagesinfo ?? []).cast<MessageInfo?>().firstWhere(
          (t) => t?.petId == petId,
          orElse: () => null,
        );
      }

      // If matched, navigate directly to Chat / Conversation Detail screen
      if (matched != null) {
        await gotoMessagePage(matched);
        return true;
      }

      // If no thread was found in inbox, but we have a valid senderId, construct a target MessageInfo
      if (senderId != null &&
          senderId.isNotEmpty &&
          senderId != _globalService.getuser()?.userId) {
        final syntheticInfo = MessageInfo(
          userId: senderId,
          petId: petId,
          name: senderName,
        );
        await gotoMessagePage(syntheticInfo);
        return true;
      }

      // Fallback: navigate to Messages list
      await _navigationService.pushNamed(
        Routes.message_info,
        data: null,
        args: TransitionType.slideRight,
      );
      return false;
    } catch (e, s) {
      debugPrint('Error opening chat thread from notification: $e\n$s');
      await _navigationService.pushNamed(
        Routes.message_info,
        data: null,
        args: TransitionType.slideRight,
      );
      return false;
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
    if (isChatLockedForAdoption) {
      _dialogService.showBeautifulToast(
          'This pet has been adopted. Conversation is closed.');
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

  bool get isPetAdopted {
    final statusRaw =
        (activePet?.status ?? currentInfo?.petStatus ?? '').trim().toLowerCase();
    return statusRaw == 'adopted' ||
        activePet?.isAdopted == true ||
        activePet?.isAdoptedClean == true;
  }

  bool get isWinningAdopterChat {
    if (!isPetAdopted) return false;
    final currentUserId =
        (user?.userId ?? senderId ?? _globalService.getuser()?.userId ?? '')
            .trim();
    final otherUserId = (receiverId ?? currentInfo?.userId ?? '').trim();
    final petOwnerId = (activePet?.donorId ?? currentInfo?.donorId ?? '').trim();
    final app = activeAdoptionApplication;
    final appStatus = (app?['status']?.toString() ?? '').trim().toLowerCase();
    final appAdopterId = (app?['adopter_id']?.toString() ?? '').trim();
    final appDonorId = (app?['donor_id']?.toString() ?? '').trim();
    final isDonor = (currentUserId.isNotEmpty &&
            petOwnerId.isNotEmpty &&
            petOwnerId == currentUserId) ||
        (currentUserId.isNotEmpty &&
            appDonorId.isNotEmpty &&
            appDonorId == currentUserId) ||
        (meets != null && (meets!.donorId ?? '').trim() == currentUserId);
    final adoptedByUserId = (activePet?.adoptedBy ??
            activePet?.adopterId ??
            currentInfo?.adoptedBy ??
            app?['adopted_by_user_id']?.toString() ??
            (appStatus == 'completed' ? appAdopterId : null) ??
            '')
        .trim();
    if (adoptedByUserId.isEmpty) return false;
    if (isDonor) return adoptedByUserId == otherUserId;
    return currentUserId.isNotEmpty && adoptedByUserId == currentUserId;
  }

  bool get isChatLockedForAdoption => isPetAdopted && !isWinningAdopterChat;

  Future<void> fetchActivePet() async {
    if (activePetId == null || activePetId!.trim().isEmpty) {
      activePet = null;
      return;
    }
    try {
      final res = await _apiService.getPetById(SinglePet(petId: activePetId!));
      if (res.errorCode == 'PA0004' && res.data != null) {
        activePet = res.dataAs(PetResponse.fromJson);
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Error fetching active pet: $e");
    }
  }

  Future<void> fetchActiveAdoptionApplication() async {
    final petId = activePetId?.trim() ?? '';
    if (petId.isEmpty) {
      activeAdoptionApplication = null;
      return;
    }
    final currentUserId =
        (user?.userId ?? senderId ?? _globalService.getuser()?.userId ?? '')
            .trim();
    final otherUserId = (receiverId ?? currentInfo?.userId ?? '').trim();
    try {
      final res = await _apiService.getAdoptionApplicationForPet(
        petId,
        otherUserId: otherUserId.isNotEmpty ? otherUserId : null,
      );
      if (res.errorCode == 'PA0004' && res.data is Map) {
        final data = Map<String, dynamic>.from(res.data as Map);
        final appPetId = (data['pet_id']?.toString() ?? '').trim();
        final appAdopterId = (data['adopter_id']?.toString() ?? '').trim();
        final appDonorId = (data['donor_id']?.toString() ?? '').trim();
        final matchesPet = appPetId == petId;
        final matchesParticipantPair = appAdopterId.isNotEmpty &&
            ((otherUserId.isNotEmpty &&
                    currentUserId.isNotEmpty &&
                    ((appAdopterId == otherUserId &&
                            appDonorId == currentUserId) ||
                        (appAdopterId == currentUserId &&
                            appDonorId == otherUserId))) ||
                (otherUserId.isEmpty &&
                    currentUserId.isNotEmpty &&
                    appAdopterId == currentUserId));
        activeAdoptionApplication =
            (matchesPet && matchesParticipantPair) ? data : null;
      } else {
        activeAdoptionApplication = null;
      }
    } catch (_) {
      activeAdoptionApplication = null;
    }
    notifyListeners();
  }

  void onMenuItemTap(String item, [BuildContext? context]) {
    final lower = item.toLowerCase();
    switch (lower) {
      case "schedule meetup":
      case "add meetup":
      case "update meetup":
        addmeetupModal();
        break;
      case "confirm meetup":
        if (context != null) openMeetupStatusSheet(context);
        break;
      case "apply for adoption":
        final isPetAdopted = (activePet?.status?.toLowerCase() == 'adopted') ||
            (activePet?.isAdopted == true) ||
            (activePet?.isAdoptedClean == true);
        if (isPetAdopted) {
          _dialogService.showBeautifulToast(
              'This pet has already been adopted and is no longer accepting applications.');
          return;
        }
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
    final isPetAdopted = (activePet?.status?.toLowerCase() == 'adopted') ||
        (activePet?.isAdopted == true) ||
        (activePet?.isAdoptedClean == true);
    if (isPetAdopted) {
      _dialogService.showBeautifulToast(
          'This pet has already been adopted and is no longer accepting applications.');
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
    final appForModal = Map<String, dynamic>.from(activeAdoptionApplication!);
    final isPetAdopted = (activePet?.status?.toLowerCase() == 'adopted') ||
        (activePet?.isAdopted == true) ||
        (activePet?.isAdoptedClean == true) ||
        (currentInfo?.petStatus?.toLowerCase() == 'adopted');
    if (isPetAdopted) {
      final currentUserId =
          (user?.userId ?? senderId ?? _globalService.getuser()?.userId ?? '')
              .trim();
      final otherUserId = (receiverId ?? currentInfo?.userId ?? '').trim();
      final petOwnerId =
          (activePet?.donorId ?? currentInfo?.donorId ?? '').trim();
      final isDonor = currentUserId.isNotEmpty &&
          petOwnerId.isNotEmpty &&
          petOwnerId == currentUserId;
      final appStatus =
          (appForModal['status']?.toString() ?? '').trim().toLowerCase();
      final appAdopterId =
          (appForModal['adopter_id']?.toString() ?? '').trim();
      final adoptedByUserId = (activePet?.adoptedBy ??
              activePet?.adopterId ??
              currentInfo?.adoptedBy ??
              appForModal['adopted_by_user_id']?.toString() ??
              (appStatus == 'completed' ? appAdopterId : null) ??
              '')
          .trim();
      final isWinningAdopter = adoptedByUserId.isNotEmpty &&
          ((isDonor && adoptedByUserId == otherUserId) ||
              (!isDonor &&
                  currentUserId.isNotEmpty &&
                  adoptedByUserId == currentUserId));
      if (!isWinningAdopter &&
          !['rejected', 'withdrawn', 'cancelled', 'closed / not selected']
              .contains(appStatus)) {
        appForModal['status'] = 'Closed / Not Selected';
      }
    }
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AdoptionReviewModal(
        application: appForModal,
        petOwnerId: activePet?.donorId,
        onReviewed: () async {
          await fetchActiveAdoptionApplication();
          notifyListeners();
        },
      ),
    );
  }

  Future<void> reviewActiveApplication(
    BuildContext context, {
    required String status,
  }) async {
    if (activeAdoptionApplication == null) {
      await fetchActiveAdoptionApplication();
    }
    final app = activeAdoptionApplication;
    if (app == null) {
      _dialogService.showBeautifulToast('No active application found for this pet.');
      return;
    }

    String? reason;
    if (status == 'Rejected') {
      if (!context.mounted) return;
      final controller = TextEditingController();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Reject Application'),
          content: TextField(
            controller: controller,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Rejection Reason *',
              hintText: 'Explain why the application is declined',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () {
                if (controller.text.trim().isEmpty) {
                  _dialogService.showBeautifulToast('Please provide a reason');
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Confirm Reject'),
            ),
          ],
        ),
      );
      reason = controller.text.trim();
      controller.dispose();
      if (confirmed != true) return;
    }

    try {
      final appId = app['application_id']?.toString() ?? '';
      final res = await _apiService.reviewAdoptionApplication(
        appId,
        status: status,
        reason: reason,
      );
      if (res.errorCode == 'PA0004') {
        _dialogService.showBeautifulToast('Application ${status.toLowerCase()} successfully.');
        await fetchActiveAdoptionApplication();
        notifyListeners();
      } else {
        final msg = res.data is Map ? res.data['message'] : res.data?.toString();
        _dialogService.showBeautifulToast(msg?.toString() ?? 'Failed to review application');
      }
    } catch (e) {
      _dialogService.showBeautifulToast('Error reviewing application: $e');
    }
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
    final currentUserId =
        (_globalService.getuser()?.userId ?? user?.userId ?? '').trim();
    if (meets != null && currentUserId.isNotEmpty) {
      if (meets!.adopterId?.trim() == currentUserId) {
        _meetupModel.isAdopter = true;
        _meetupModel.isDonor = false;
      } else if (meets!.donorId?.trim() == currentUserId) {
        _meetupModel.isAdopter = false;
        _meetupModel.isDonor = true;
      }
      return;
    }

    final app = activeAdoptionApplication;
    final appAdopterId = (app?['adopter_id']?.toString() ?? '').trim();
    final appDonorId = (app?['donor_id']?.toString() ?? '').trim();
    final petOwnerId =
        (activePet?.donorId ?? currentInfo?.donorId ?? '').trim();

    final isSentByMe = currentUserId.isNotEmpty && appAdopterId == currentUserId;
    final isReceivedForMyPet = !isSentByMe &&
        currentUserId.isNotEmpty &&
        (appDonorId == currentUserId || petOwnerId == currentUserId);

    if (isSentByMe) {
      _meetupModel.isAdopter = true;
      _meetupModel.isDonor = false;
    } else if (isReceivedForMyPet) {
      _meetupModel.isAdopter = false;
      _meetupModel.isDonor = true;
    } else if (petOwnerId.isNotEmpty && currentUserId.isNotEmpty) {
      _meetupModel.isAdopter = true;
      _meetupModel.isDonor = false;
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

      if (user == null) return;
      listItems = [];

      // Fetch active application if pet is present before resolving per-application role
      if (activePetId != null && activePetId!.isNotEmpty) {
        if (activePet == null) {
          await fetchActivePet();
        }
        await fetchActiveAdoptionApplication();
      }
      checkRole();

      final appStatus = (activeAdoptionApplication?['status'] ?? '')
          .toString()
          .toLowerCase()
          .trim();

      final isPetAdopted = (activePet?.status?.toLowerCase() == 'adopted') ||
          (activePet?.isAdopted == true) ||
          (activePet?.isAdoptedClean == true) ||
          (currentInfo?.petStatus?.toLowerCase() == 'adopted');

      if (_meetupModel.isDonor) {
        _meetupModel.isAdopter = false;
        _meetupModel.isDonor = true;

        if (activeAdoptionApplication != null) {
          listItems.add("Review Application");
        }

        if (!isPetAdopted) {
          if (meets == null) {
            if (appStatus == 'approved') {
              listItems.add("Schedule Meetup");
              _meetupModel.isLock();
            }
          } else {
            listItems.add("Update Meetup");
          }
        }
      } else {
        await addAdopterActions();

        if (activePetId != null && activePetId!.isNotEmpty) {
          if (!isPetAdopted) {
            if (activeAdoptionApplication == null) {
              listItems.add("Apply for Adoption");
            } else {
              listItems.add("View Application");
            }
          } else if (activeAdoptionApplication != null) {
            listItems.add("View Application");
          }
        }

        if (!isPetAdopted && meets != null) {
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

  static String _threadPetKey(String? petId, String? petName) {
    if (petId != null && petId.trim().isNotEmpty) {
      return 'id:${petId.trim()}';
    }
    if (petName != null && petName.trim().isNotEmpty) {
      return 'name:${petName.trim().toLowerCase()}';
    }
    return 'direct';
  }

  Future<bool> deleteConversation({
    required String otherUserId,
    String? petId,
    String? petName,
  }) async {
    final targetUserId = otherUserId.trim();
    if (targetUserId.isEmpty) return false;
    try {
      final res = await _apiService.deleteConversation(
        targetUserId,
        petId: petId,
        petName: petName,
      );
      if (res.errorCode == "PA0004") {
        final targetPetKey = _threadPetKey(petId, petName);
        bool matches(MessageInfo t) =>
            t.userId.trim() == targetUserId &&
            _threadPetKey(t.petId, t.petName) == targetPetKey;

        messagesinfo?.removeWhere(matches);
        filteredMessage?.removeWhere(matches);

        if (receiverId?.trim() == targetUserId &&
            _threadPetKey(activePetId, currentInfo?.petName) == targetPetKey) {
          disposeSocket();
          messages = [];
          currentInfo = null;
          receiverId = null;
          activePetId = null;
          activePet = null;
          selectedMessage = null;
        }
        notifyListeners();
        return true;
      }
      _dialogService.showBeautifulToast(
          'Could not delete this chat. Please try again.');
      return false;
    } catch (e, s) {
      _globalService.logError(
          "Error Occured While Deleting Conversation", e.toString(), s);
      _dialogService.showBeautifulToast(
          'Could not delete this chat. Please try again.');
      return false;
    }
  }

  Future<bool> initiateAndOpenChat({
    required String petId,
    String? adopterId,
    String? adopterName,
    String? adopterEmail,
    String? petName,
    String? petImage,
  }) async {
    final cleanPetId = petId.trim();
    if (cleanPetId.isEmpty) {
      _dialogService.showBeautifulToast('Pet information is missing.');
      return false;
    }
    try {
      final res = await _apiService.initiateChat(
        cleanPetId,
        adopterId: adopterId,
        otherUserId: adopterId,
      );
      if (res.errorCode == 'PA0004' && res.data is Map) {
        final data = Map<String, dynamic>.from(res.data as Map);
        final currentUserId = _globalService.getuser()?.userId ?? '';
        final donorId = data['donor_id']?.toString() ?? '';
        final resolvedAdopterId = data['adopter_id']?.toString() ?? adopterId ?? '';
        final targetUserId = (data['other_user_id']?.toString().isNotEmpty == true)
            ? data['other_user_id'].toString()
            : (donorId == currentUserId ? resolvedAdopterId : donorId);

        if (targetUserId.isEmpty) {
          _dialogService.showBeautifulToast(
              'Could not identify the recipient for this chat.');
          return false;
        }

        final info = MessageInfo(
          userId: targetUserId,
          name: data['other_name']?.toString() ?? adopterName ?? 'User',
          email: data['other_email']?.toString() ?? adopterEmail ?? adopterName,
          profileImage: data['other_profile_image']?.toString(),
          petId: data['pet_id']?.toString() ?? cleanPetId,
          petName: data['pet_name']?.toString() ?? petName,
          petImage: data['pet_image']?.toString() ?? petImage,
          donorId: donorId.isNotEmpty ? donorId : null,
          adopterId: resolvedAdopterId.isNotEmpty ? resolvedAdopterId : null,
        );
        await gotoMessagePage(info);
        return true;
      }

      String msg = 'Could not open chat with adopter.';
      if (res.data is Map && res.data['message'] != null) {
        msg = res.data['message'].toString();
      }
      _dialogService.showBeautifulToast(msg);
      return false;
    } catch (e, s) {
      _globalService.logError(
          'Error Occured While Initiating Chat', e.toString(), s);
      _dialogService.showBeautifulToast('Could not open chat. Please try again.');
      return false;
    }
  }
}
