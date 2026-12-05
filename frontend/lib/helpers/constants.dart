// ignore_for_file: constant_identifier_names, non_constant_identifier_names

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

final Gradient appBarGradient = const LinearGradient(
  colors: [Color(0xFF3D1B00), Color(0xFFFF7700)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

double height = 800;
double width = 400;

// ==============================================
// URLs
// ==============================================
const String API_URL_DEFINE = String.fromEnvironment('API_URL');
const String LOCAL_WEB_URL = "http://localhost:3000";
const String EMULATOR_URL = "http://10.0.2.2:3000";
const String LAN_PHONE_URL = "http://172.20.10.6:3000";
const String LOCAL_DEVICE_URL = "http://localhost:3000";

String? _discoveredHost;

String? get discoveredHost => _discoveredHost;

void setDiscoveredHost(String host) {
  _discoveredHost = host;
}

// Dynamic server URL that works everywhere (Chrome Web, Desktop, Emulator, Physical Mobile Phone)
String get server_url {
  if (API_URL_DEFINE.isNotEmpty) return API_URL_DEFINE;
  if (_discoveredHost != null && _discoveredHost!.isNotEmpty) {
    return _discoveredHost!;
  }
  if (kIsWeb) return LOCAL_WEB_URL;
  if (defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS) {
    return EMULATOR_URL;
  }
  return LOCAL_DEVICE_URL;
}

// For debugging - print current configuration safely on all platforms including Web
class ApiConfig {
  static String get baseUrl => server_url;
}

void printApiConfig() {
  debugPrint("=====================================");
  debugPrint("🌐 API Configuration:");
  debugPrint("   Server URL: $server_url");
  debugPrint("   Platform: ${kIsWeb ? 'web' : defaultTargetPlatform.name}");
  debugPrint("   Debug Mode: $kDebugMode");
  debugPrint("=====================================");
}

String PUBLISH_KEY =
    "pk_test_51P71EDP60I2IMTaCJn7ucGnRl9y8MT4CePtyLOeBgCAmmtBP0fj9tG3Z3KDtXkMKSyzTRTvtpSMotL8fKSNn1GXF00SbHcA54Q";