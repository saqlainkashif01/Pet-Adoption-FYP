import 'package:flutter/material.dart';
import 'package:petadoption/models/hive_models/user.dart';
import 'package:petadoption/services/logging_service.dart';
import 'package:petadoption/helpers/locator.dart';

import '../helpers/constants.dart';
import '../viewModel/favourite_viewmodel.dart';

class GlobalService {
  LoggingService get _loggingService => locator<LoggingService>();
  FavouriteViewmodel get favouriteViewmodel => locator<FavouriteViewmodel>();

  // CACHE: Prevents the app from being "Not Reachable" while waiting for Firestore
  String? _cachedHost;

  User? _user;

  User? getuser() => _user;
  User? setuser(User? value, {bool resetActiveRole = true}) {
    final bool userChanged =
        value == null || _user == null || value.userId != _user!.userId;
    _user = value;
    if (resetActiveRole || userChanged) {
      // Every login / session restore starts in the account's primary role.
      _activeRole = null;
      activeRoleNotifier.value = activeRole;
    } else if (isNgoUser || primaryRole.toLowerCase() == 'admin') {
      _activeRole = null;
      activeRoleNotifier.value = activeRole;
    }
    return _user;
  }

  // --- SESSION ACTIVE ROLE (in-memory only, never written to MySQL) ---
  String? _activeRole;
  final ValueNotifier<String> activeRoleNotifier = ValueNotifier<String>('');

  /// Role stored in the `users` table. Never changes when switching modes.
  String get primaryRole => _user?.role ?? '';

  /// Role the current session is acting as (defaults to [primaryRole]).
  String get activeRole =>
      (isNgoUser || primaryRole.toLowerCase() == 'admin')
          ? primaryRole
          : (_activeRole ?? primaryRole);

  bool get isNgoUser =>
      primaryRole.toLowerCase() == 'ngo' ||
      (_user?.isNgo == true) ||
      (_user?.orgName != null && _user!.orgName!.trim().isNotEmpty);

  bool get canSwitchToAdopter =>
      !isNgoUser && primaryRole.toLowerCase() == 'donor';
  bool get canSwitchToDonor =>
      !isNgoUser && primaryRole.toLowerCase() == 'adopter';
  bool get canSwitchMode => canSwitchToAdopter || canSwitchToDonor;
  bool get isInAdopterMode =>
      canSwitchToAdopter && activeRole.toLowerCase() == 'adopter';
  bool get isInDonorMode =>
      canSwitchToDonor && activeRole.toLowerCase() == 'donor';
  bool get isSwitchedMode =>
      _activeRole != null &&
      _activeRole!.toLowerCase() != primaryRole.toLowerCase();

  void setActiveRole(String role) {
    if (isNgoUser) return;
    final target = role.toLowerCase();
    final primary = primaryRole.toLowerCase();
    if (target == primary) {
      _activeRole = null;
    } else if ((target == 'adopter' && canSwitchToAdopter) ||
        (target == 'donor' && canSwitchToDonor)) {
      _activeRole = role;
    } else {
      return;
    }
    activeRoleNotifier.value = activeRole;
  }

  Future<void> getfavourites() async {
    await favouriteViewmodel.getFavourites();
  }

  // --- LOGGING WITH SAFE CHECK ---
  void log(String message, {bool vti = false}) {
    try {
      if (vti) {
        _loggingService.logVti(message);
      } else {
        _loggingService.logInfo(message);
      }
    } catch (e) {
      debugPrint("LOG (fallback): $message");
    }
  }

  void logCC(String message, {bool request = false}) {
    try {
      _loggingService.logCC(message, request: request);
    } catch (e) {
      debugPrint("LOGCC (fallback): $message");
    }
  }

  void logError(String message, dynamic error, StackTrace? stack) {
    try {
      _loggingService.logError(message, error, stack);
    } catch (e) {
      debugPrint("ERROR (fallback): $message - $error");
    }
  }

  void logWarning(String message) {
    try {
      _loggingService.logWarning(message);
    } catch (e) {
      debugPrint("WARNING (fallback): $message");
    }
  }

  // --- INITIALIZATION ---
  Future<void> init() async {
    debugPrint("🚀 GlobalService: init() started");
    try {
      String host = await getHost();
      debugPrint("🚀 GlobalService: init() finished. Current Host: $host");

      log("GlobalService initialized successfully");
    } catch (e, s) {
      debugPrint("❌ GlobalService: init() failed: $e");
      debugPrint("Error details: $e - $s");
    }
  }

  // --- URL FETCHING ---
  Future<String> getHost() async {
    _cachedHost = server_url;
    debugPrint("🚀 GlobalService: Using Host: $_cachedHost");
    debugPrint("🔍 URL Check - Is HTTPS? ${_cachedHost!.startsWith('https')}");
    return _cachedHost!;
  }
}
