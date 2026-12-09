import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/response_models/pet_response.dart';
import 'package:petadoption/services/global_service.dart';

class CurrentLocation {
  static final CurrentLocation _instance = CurrentLocation._internal();
  factory CurrentLocation() => _instance;
  CurrentLocation._internal();

  LatLng? _cachedReferenceCoords;
  bool _gpsLookupAttempted = false;
  Future<LatLng?>? _inFlightReferenceLookup;

  /// Synchronous access to the viewer's resolved reference coordinates:
  /// 1. Cached live GPS coordinates from this session, OR
  /// 2. Logged-in user's saved profile coordinates (`latitude`, `longitude`).
  /// Returns `null` if neither is available.
  LatLng? get cachedReferenceCoordinates {
    if (_cachedReferenceCoords != null) {
      return _cachedReferenceCoords;
    }
    return _savedProfileCoordinates;
  }

  LatLng? get _savedProfileCoordinates {
    if (!locator.isRegistered<GlobalService>()) return null;
    final user = locator<GlobalService>().getuser();
    if (user?.latitude != null && user?.longitude != null) {
      return LatLng(user!.latitude!, user.longitude!);
    }
    return null;
  }

  /// Resolves and caches the single source of truth for the viewer's
  /// reference coordinates using the priority order:
  /// 1. Live `Geolocator.getCurrentPosition()` (including Chrome Web), OR
  /// 2. Logged-in user's saved profile coordinates (`latitude`, `longitude`), OR
  /// 3. `null` if neither live GPS nor profile coordinates exist.
  Future<LatLng?> resolveReferenceCoordinates({bool forceRefresh = false}) {
    if (!forceRefresh && _cachedReferenceCoords != null) {
      return Future.value(_cachedReferenceCoords);
    }
    if (_inFlightReferenceLookup != null) {
      return _inFlightReferenceLookup!;
    }
    _inFlightReferenceLookup =
        _resolveReferenceCoordinatesInternal(forceRefresh: forceRefresh)
            .whenComplete(() {
      _inFlightReferenceLookup = null;
    });
    return _inFlightReferenceLookup!;
  }

  Future<LatLng?> _resolveReferenceCoordinatesInternal(
      {required bool forceRefresh}) async {
    if (forceRefresh || !_gpsLookupAttempted) {
      _gpsLookupAttempted = true;
      final pos = await _tryGetLivePosition();
      if (pos != null) {
        _cachedReferenceCoords = LatLng(pos.latitude, pos.longitude);
        return _cachedReferenceCoords;
      }
      if (forceRefresh) {
        _cachedReferenceCoords = null;
      }
    }

    return _savedProfileCoordinates;
  }

  /// Requests permission cleanly (including on Chrome Web) and returns live GPS
  /// coordinates, or `null` if unavailable/denied/timed out without throwing.
  Future<Position?> _tryGetLivePosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      return await Geolocator.getCurrentPosition()
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      return null;
    }
  }

  /// Haversine distance in kilometers, rounded to 1 decimal place to match
  /// the backend `haversineDistanceKm` calculation.
  static double haversineDistanceKm(
      double lat1, double lon1, double lat2, double lon2) {
    const double earthRadiusKm = 6371.0;
    final double dLat = _toRadians(lat2 - lat1);
    final double dLon = _toRadians(lon2 - lon1);
    final double a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_toRadians(lat1)) *
            math.cos(_toRadians(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return double.parse((earthRadiusKm * c).toStringAsFixed(1));
  }

  static double _toRadians(double degrees) => degrees * math.pi / 180.0;

  /// Computes the distance in km from the viewer's single-source-of-truth
  /// reference coordinates to [pet]. Returns `null` if neither live GPS nor
  /// saved profile coordinates are available.
  double? distanceToPet(PetResponse pet) {
    final ref = cachedReferenceCoordinates;
    if (ref == null) return null;
    if (pet.latitude != null && pet.longitude != null) {
      return haversineDistanceKm(
          ref.latitude, ref.longitude, pet.latitude!, pet.longitude!);
    }
    return pet.distanceKm;
  }
  static String formatNominatimAddress(Map<String, dynamic> addr) {
    // 1. Block / Neighbourhood / Society
    final neighbourhood = addr['neighbourhood']?.toString().trim();
    final suburb = addr['suburb']?.toString().trim();
    final quarter = addr['quarter']?.toString().trim();
    final residential = addr['residential']?.toString().trim();
    final road = addr['road']?.toString().trim();
    final housingEstate =
        (addr['housing_estate'] ?? addr['subdivision'])?.toString().trim();
    final hamlet = (addr['hamlet'] ?? addr['village'])?.toString().trim();
    final amenity =
        (addr['amenity'] ?? addr['building'] ?? addr['name'])?.toString().trim();

    // 2. City
    final rawCity = (addr['city'] ??
            addr['town'] ??
            addr['municipality'] ??
            addr['county'] ??
            addr['city_district'] ??
            addr['state_district'])
        ?.toString()
        .trim();

    String? city = rawCity;
    if (city != null) {
      city = city
          .replaceAll(RegExp(r'\s+City\s+Tehsil', caseSensitive: false), '')
          .replaceAll(RegExp(r'\s+Tehsil', caseSensitive: false), '')
          .replaceAll(RegExp(r'\s+District', caseSensitive: false), '')
          .trim();
    }

    // 3. Country
    final country = addr['country']?.toString().trim();

    final areaList = <String>[];

    void addPart(String? part) {
      if (part == null || part.isEmpty) return;
      if (city != null && part.toLowerCase() == city.toLowerCase()) return;
      if (country != null && part.toLowerCase() == country.toLowerCase()) return;
      for (final existing in areaList) {
        if (existing.toLowerCase() == part.toLowerCase() ||
            existing.toLowerCase().contains(part.toLowerCase())) {
          return;
        }
      }
      for (int i = 0; i < areaList.length; i++) {
        if (part.toLowerCase().contains(areaList[i].toLowerCase())) {
          areaList[i] = part;
          return;
        }
      }
      areaList.add(part);
    }

    addPart(amenity);
    addPart(neighbourhood);
    addPart(quarter);
    addPart(suburb);
    addPart(residential);
    addPart(housingEstate);
    if (areaList.isEmpty) {
      addPart(road);
      addPart(hamlet);
      addPart(addr['city_district']?.toString().trim());
    }

    final area = areaList.take(2).join(', ');

    final finalParts = <String>[];
    if (area.isNotEmpty) finalParts.add(area);
    if (city != null &&
        city.isNotEmpty &&
        !area.toLowerCase().contains(city.toLowerCase())) {
      finalParts.add(city);
    }
    if (country != null && country.isNotEmpty) {
      finalParts.add(country);
    }

    return finalParts.join(', ');
  }

  static String formatPlacemarkAddress(Placemark placemark) {
    final areaList = <String>[];
    void addPart(String? s) {
      if (s == null || s.trim().isEmpty) return;
      final part = s.trim();
      for (final existing in areaList) {
        if (existing.toLowerCase() == part.toLowerCase() ||
            existing.toLowerCase().contains(part.toLowerCase())) {
          return;
        }
      }
      for (int i = 0; i < areaList.length; i++) {
        if (part.toLowerCase().contains(areaList[i].toLowerCase())) {
          areaList[i] = part;
          return;
        }
      }
      areaList.add(part);
    }

    addPart(placemark.subThoroughfare);
    addPart(placemark.thoroughfare);
    addPart(placemark.subLocality);

    final area = areaList.take(2).join(', ');
    final city = (placemark.locality?.trim().isNotEmpty == true
            ? placemark.locality
            : (placemark.subAdministrativeArea?.trim().isNotEmpty == true
                ? placemark.subAdministrativeArea
                : placemark.administrativeArea))
        ?.trim();
    final country = placemark.country?.trim();

    final parts = <String>[];
    if (area.isNotEmpty) parts.add(area);
    if (city != null &&
        city.isNotEmpty &&
        !area.toLowerCase().contains(city.toLowerCase())) {
      parts.add(city);
    }
    if (country != null && country.isNotEmpty) {
      parts.add(country);
    }

    return parts.join(', ');
  }

  Future<String> reverseGeocode(double latitude, double longitude) async {
    // 1. Try OpenStreetMap Nominatim reverse geocoding
    try {
      final url = Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=json&lat=$latitude&lon=$longitude&addressdetails=1&accept-language=en');
      final response = await http.get(url, headers: {
        'User-Agent': 'PetAdoption/1.0 (meetup location geocoding)',
        'Accept': 'application/json',
      }).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map<String, dynamic> && data['address'] is Map) {
          final formatted = formatNominatimAddress(
              Map<String, dynamic>.from(data['address'] as Map));
          if (formatted.trim().isNotEmpty) {
            return formatted.trim();
          }
        }
      }
    } catch (e) {
      debugPrint('Nominatim reverse geocode lookup failed: $e');
    }

    // 2. Mobile fallback using native geocoding plugin placemarks
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        final placemarks = await placemarkFromCoordinates(latitude, longitude);
        if (placemarks.isNotEmpty) {
          final formatted = formatPlacemarkAddress(placemarks.first);
          if (formatted.trim().isNotEmpty) {
            return formatted.trim();
          }
        }
      }
    } catch (e) {
      debugPrint('Placemark fallback lookup failed: $e');
    }

    // 3. Fallback to clean coordinate string
    return '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';
  }

  Future<String> getAddressFromLatLngString(
      String? latitudeStr, String? longitudeStr) async {
    if (latitudeStr == null ||
        longitudeStr == null ||
        latitudeStr.trim().isEmpty ||
        longitudeStr.trim().isEmpty) {
      return '';
    }

    final latitude = double.tryParse(latitudeStr.trim());
    final longitude = double.tryParse(longitudeStr.trim());

    if (latitude == null || longitude == null) {
      return '';
    }

    return await reverseGeocode(latitude, longitude);
  }

  Future<String?> getAddressFromLatLng(Position position) async {
    final address = await reverseGeocode(position.latitude, position.longitude);
    return address.isNotEmpty ? address : null;
  }

  Future<Position> getCurrentPosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Location services are disabled.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Location permissions are denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return Future.error('Location permissions are permanently denied.');
    }

    return await Geolocator.getCurrentPosition();
  }
}
