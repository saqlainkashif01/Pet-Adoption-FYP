import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;

class CurrentLocation {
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
