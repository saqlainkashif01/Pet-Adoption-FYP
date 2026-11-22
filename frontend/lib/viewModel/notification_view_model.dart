import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../helpers/locator.dart';
import '../models/response_models/notification_item.dart';
import '../services/global_service.dart';
import '../services/http_service.dart';
import '../services/pref_service.dart';
import 'base_view_model.dart';

class NotificationViewModel extends BaseViewModel {
  HttpService get _httpService => locator<HttpService>();
  PrefService get _prefService => locator<PrefService>();
  GlobalService get _globalService => locator<GlobalService>();

  NotificationViewModel() {
    if (locator.isRegistered<GlobalService>()) {
      _globalService.activeRoleNotifier.addListener(_onActiveRoleChanged);
    }
  }

  void _onActiveRoleChanged() {
    fetchNotifications(silent: true);
  }

  @override
  void dispose() {
    if (locator.isRegistered<GlobalService>()) {
      _globalService.activeRoleNotifier.removeListener(_onActiveRoleChanged);
    }
    super.dispose();
  }

  String get activeRole {
    try {
      if (locator.isRegistered<GlobalService>()) {
        final role = _globalService.activeRole.trim().toLowerCase();
        if (role.isNotEmpty) return role;
      }
    } catch (_) {}
    return '';
  }

  List<NotificationItem> _notifications = [];
  List<NotificationItem> get notifications => _notifications;

  int _unreadCount = 0;
  int get unreadCount => _unreadCount;
  bool get hasUnread => _unreadCount > 0;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  Future<void> fetchNotifications({bool silent = false, String? role}) async {
    try {
      final isLoggedIn = await _prefService.getBool(PrefKey.isLoggedIn);
      if (!isLoggedIn) {
        _notifications = [];
        _unreadCount = 0;
        notifyListeners();
        return;
      }

      if (!silent) {
        _isLoading = true;
        _errorMessage = null;
        notifyListeners();
      }

      final targetRole = (role != null && role.trim().isNotEmpty)
          ? role.trim().toLowerCase()
          : activeRole;
      final endpoint = targetRole.isNotEmpty
          ? 'api/notifications?role=$targetRole'
          : 'api/notifications';

      final response = await _httpService.getData(endpoint);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = json.decode(response.body);
        final list = (body['notifications'] ?? body['data']?['notifications'] ?? []) as List? ?? [];
        _notifications = list
            .map((item) => NotificationItem.fromJson(item as Map<String, dynamic>))
            .toList();

        final rawCount = body['unread_count'] ?? body['data']?['unread_count'];
        if (rawCount != null) {
          _unreadCount = int.tryParse(rawCount.toString()) ?? 0;
        } else {
          _unreadCount = _notifications.where((n) => !n.isRead).length;
        }
        _errorMessage = null;
      } else {
        if (!silent) {
          final body = json.decode(response.body);
          _errorMessage = body['message'] ?? 'Failed to load notifications';
        }
      }
    } catch (e) {
      if (!silent) {
        _errorMessage = 'Network error: ${e.toString()}';
      }
    } finally {
      if (!silent) {
        _isLoading = false;
      }
      notifyListeners();
    }
  }

  Future<void> markAsRead(NotificationItem notification) async {
    if (notification.isRead) return;

    notification.isRead = true;
    if (_unreadCount > 0) {
      _unreadCount--;
    }
    notifyListeners();

    try {
      await _httpService.patchData('api/notifications/${notification.id}/read', {});
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
    }
  }

  Future<void> markAllAsRead({String? role}) async {
    for (var n in _notifications) {
      n.isRead = true;
    }
    _unreadCount = 0;
    notifyListeners();

    try {
      final targetRole = (role != null && role.trim().isNotEmpty)
          ? role.trim().toLowerCase()
          : activeRole;
      final endpoint = targetRole.isNotEmpty
          ? 'api/notifications/read-all?role=$targetRole'
          : 'api/notifications/read-all';
      await _httpService.patchData(
        endpoint,
        targetRole.isNotEmpty ? {'role': targetRole} : {},
      );
    } catch (e) {
      debugPrint('Error marking all notifications as read: $e');
    }
  }
}
