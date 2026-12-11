import 'dart:async';
import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import '../../helpers/current_location.dart';

class _QuickArea {
  final String name;
  final String fullName;
  final double latitude;
  final double longitude;

  const _QuickArea({
    required this.name,
    required this.fullName,
    required this.latitude,
    required this.longitude,
  });
}

class _LocationSearchResult {
  final String title;
  final String subtitle;
  final String fullDisplayName;
  final double latitude;
  final double longitude;

  const _LocationSearchResult({
    required this.title,
    required this.subtitle,
    required this.fullDisplayName,
    required this.latitude,
    required this.longitude,
  });
}

class ListingLocationMapPicker extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final String? initialLabel;
  final void Function(double latitude, double longitude, String locationLabel)
      onLocationChanged;
  final String title;
  final String searchLabel;
  final String searchHint;
  final bool enabled;
  final bool validateNonEmpty;
  final String emptyValidationMessage;

  const ListingLocationMapPicker({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.initialLabel,
    required this.onLocationChanged,
    this.title = 'Listing Location & Map Pin',
    this.searchLabel = 'Area / Landmark',
    this.searchHint = 'e.g. Johar Town, Lahore',
    this.enabled = true,
    this.validateNonEmpty = false,
    this.emptyValidationMessage = 'Please enter or pick a location',
  });

  @override
  State<ListingLocationMapPicker> createState() =>
      _ListingLocationMapPickerState();
}

class _ListingLocationMapPickerState extends State<ListingLocationMapPicker> {
  static const Color espresso = Color(0xFF3D1B00);
  static const Color amber = Color(0xFFFF7700);
  static const Color cream = Color(0xFFFFF8EE);

  static const List<_QuickArea> _quickAreas = [
    _QuickArea(
      name: 'Johar Town',
      fullName: 'Johar Town, Lahore',
      latitude: 31.4697,
      longitude: 74.2728,
    ),
    _QuickArea(
      name: 'DHA',
      fullName: 'DHA, Lahore',
      latitude: 31.4815,
      longitude: 74.3980,
    ),
    _QuickArea(
      name: 'Gulberg',
      fullName: 'Gulberg, Lahore',
      latitude: 31.5117,
      longitude: 74.3537,
    ),
    _QuickArea(
      name: 'Model Town',
      fullName: 'Model Town, Lahore',
      latitude: 31.4883,
      longitude: 74.3217,
    ),
    _QuickArea(
      name: 'Bahria Town',
      fullName: 'Bahria Town, Lahore',
      latitude: 31.3683,
      longitude: 74.1802,
    ),
    _QuickArea(
      name: 'Wapda Town',
      fullName: 'Wapda Town, Lahore',
      latitude: 31.4326,
      longitude: 74.2638,
    ),
  ];

  late LatLng _selectedPoint;
  late final MapController _mapController;
  late final TextEditingController _labelController;
  Timer? _debounceTimer;

  bool _isLocating = false;
  bool _isGeocoding = false;
  bool _isSearching = false;
  bool _showNoResults = false;
  String _detectedCity = 'Lahore';
  List<_LocationSearchResult> _suggestions = [];

  static const Map<String, String> _acronymExpansions = {
    'numl': 'National University of Modern Languages Lahore',
    'minhaj': 'Minhaj University Lahore',
    'mul': 'Minhaj University Lahore',
    'umt': 'University of Management and Technology Lahore',
    'ucp': 'University of Central Punjab Lahore',
    'lums': 'Lahore University of Management Sciences',
    'uet': 'University of Engineering and Technology Lahore',
    'fast': 'National University of Computer and Emerging Sciences Lahore',
    'itu': 'Information Technology University Lahore',
    'gcu': 'Government College University Lahore',
    'fccu': 'Forman Christian College Lahore',
    'bnu': 'Beaconhouse National University Lahore',
    'pu': 'University of the Punjab Lahore',
  };

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _selectedPoint =
        (widget.initialLatitude != null && widget.initialLongitude != null)
            ? LatLng(widget.initialLatitude!, widget.initialLongitude!)
            : const LatLng(31.5204, 74.3587); // Lahore default

    _labelController = TextEditingController(text: widget.initialLabel ?? '');
    _labelController.addListener(_onLabelChanged);

    // If initial label is empty, try reverse geocoding the initial point
    if (_labelController.text.trim().isEmpty) {
      _reverseGeocodePoint(_selectedPoint);
    } else {
      _extractCityFromAddress(_labelController.text.trim());
      widget.onLocationChanged(
        _selectedPoint.latitude,
        _selectedPoint.longitude,
        _labelController.text.trim(),
      );
    }
  }

  void _extractCityFromAddress(String address) {
    final parts = address.split(',').map((p) => p.trim()).toList();
    if (parts.length >= 2) {
      for (final p in parts.reversed) {
        final pLower = p.toLowerCase();
        if (pLower != 'pakistan' &&
            pLower != 'punjab' &&
            pLower != 'sindh' &&
            pLower != 'khyber pakhtunkhwa' &&
            pLower != 'balochistan' &&
            pLower != 'islamabad' &&
            p.isNotEmpty) {
          _detectedCity = p;
          break;
        }
      }
    }
  }

  String _expandQuery(String rawQuery) {
    String text = rawQuery.trim();
    if (text.isEmpty) return text;

    for (final entry in _acronymExpansions.entries) {
      final pattern =
          RegExp('\\b${RegExp.escape(entry.key)}\\b', caseSensitive: false);
      text = text.replaceAll(pattern, entry.value);
    }
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  void _onLabelChanged() {
    widget.onLocationChanged(
      _selectedPoint.latitude,
      _selectedPoint.longitude,
      _labelController.text.trim(),
    );
    if (mounted) setState(() {});
  }

  void _onSearchQueryChanged(String query) {
    _debounceTimer?.cancel();
    final trimmed = query.trim();
    if (trimmed.length < 2) {
      if (_suggestions.isNotEmpty || _showNoResults) {
        setState(() {
          _suggestions = [];
          _isSearching = false;
          _showNoResults = false;
        });
      }
      return;
    }
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _performSearch(trimmed);
    });
  }

  Future<List<_LocationSearchResult>> _fetchNominatim(String queryText) async {
    final lat = _selectedPoint.latitude;
    final lng = _selectedPoint.longitude;
    final uri = Uri.parse(
      'https://nominatim.openstreetmap.org/search?format=json&limit=6&addressdetails=1&accept-language=en'
      '&countrycodes=pk'
      '&viewbox=${lng - 0.35},${lat + 0.35},${lng + 0.35},${lat - 0.35}&bounded=0'
      '&q=${Uri.encodeComponent(queryText)}',
    );

    try {
      final response = await http.get(
        uri,
        headers: {
          'User-Agent':
              'PetAdoption/1.0 (meetup location search; contact: support@petadoption.app)',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 4));

      if (response.statusCode != 200) return [];
      final decoded = jsonDecode(response.body);
      if (decoded is! List) return [];

      final list = <_LocationSearchResult>[];
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        final parsed = _parseNominatimItem(item);
        if (parsed != null) list.add(parsed);
      }
      return list;
    } catch (e) {
      debugPrint('Nominatim fetch error: $e');
      return [];
    }
  }

  Future<List<_LocationSearchResult>> _fetchPhoton(String queryText) async {
    final lat = _selectedPoint.latitude;
    final lon = _selectedPoint.longitude;
    final uri = Uri.parse(
      'https://photon.komoot.io/api/?q=${Uri.encodeComponent(queryText)}'
      '&lat=$lat&lon=$lon&limit=6',
    );

    try {
      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'User-Agent': 'PetAdoption/1.0',
        },
      ).timeout(const Duration(seconds: 4));

      if (response.statusCode != 200) return [];
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return [];
      final features = decoded['features'];
      if (features is! List) return [];

      final list = <_LocationSearchResult>[];
      for (final f in features) {
        if (f is! Map<String, dynamic>) continue;
        final parsed = _parsePhotonFeature(f);
        if (parsed != null) list.add(parsed);
      }
      return list;
    } catch (e) {
      debugPrint('Photon fetch error: $e');
      return [];
    }
  }

  _LocationSearchResult? _parsePhotonFeature(Map<String, dynamic> feature) {
    final props = feature['properties'];
    final geom = feature['geometry'];
    if (props is! Map<String, dynamic> || geom is! Map<String, dynamic>) {
      return null;
    }

    // Filter results strictly to Pakistan
    final countryCode = props['countrycode']?.toString().toUpperCase();
    if (countryCode != null && countryCode != 'PK') {
      return null;
    }

    final coordinates = geom['coordinates'];
    if (coordinates is! List || coordinates.length < 2) return null;
    final lon = double.tryParse(coordinates[0].toString());
    final lat = double.tryParse(coordinates[1].toString());
    if (lat == null || lon == null) return null;

    String title = (props['name']?.toString() ?? '').trim();
    final street = (props['street'] ?? props['housenumber'])?.toString().trim();
    final district =
        (props['district'] ?? props['locality'])?.toString().trim();
    final city = (props['city'] ?? props['county'])?.toString().trim();
    final state = props['state']?.toString().trim();

    if (city != null && city.isNotEmpty) {
      final cleanCity = city
          .replaceAll(RegExp(r'\s+City\s+Tehsil', caseSensitive: false), '')
          .replaceAll(RegExp(r'\s+Tehsil', caseSensitive: false), '')
          .replaceAll(RegExp(r'\s+District', caseSensitive: false), '')
          .trim();
      if (cleanCity.isNotEmpty) {
        _detectedCity = cleanCity;
      }
    }

    if (title.isEmpty) {
      title = (props['osm_value'] ?? district ?? street ?? 'Place')
          .toString()
          .trim();
    }

    final subtitleParts = <String>[];
    void addSubPart(String? p) {
      if (p == null || p.trim().isEmpty) return;
      final clean = p.trim();
      if (clean.toLowerCase() == title.toLowerCase()) return;
      if (!subtitleParts
          .any((item) => item.toLowerCase() == clean.toLowerCase())) {
        subtitleParts.add(clean);
      }
    }

    addSubPart(street);
    addSubPart(district);
    addSubPart(city);
    addSubPart(state);

    final subtitle = subtitleParts.join(', ');
    final fullDisplayName = subtitle.isNotEmpty &&
            !title.toLowerCase().contains(subtitle.toLowerCase())
        ? '$title, $subtitle'
        : title;

    return _LocationSearchResult(
      title: title,
      subtitle: subtitle,
      fullDisplayName: fullDisplayName,
      latitude: lat,
      longitude: lon,
    );
  }

  Future<List<_LocationSearchResult>> _fetchHybridPlaces(
      String queryText) async {
    final futures = await Future.wait([
      _fetchPhoton(queryText),
      _fetchNominatim(queryText),
    ]);

    final photonResults = futures[0];
    final nominatimResults = futures[1];

    final combined = <_LocationSearchResult>[];

    void addUnique(List<_LocationSearchResult> source) {
      for (final item in source) {
        final alreadyPresent = combined.any((existing) {
          final latDiff = (existing.latitude - item.latitude).abs();
          final lonDiff = (existing.longitude - item.longitude).abs();
          return latDiff < 0.002 && lonDiff < 0.002;
        });
        if (!alreadyPresent) {
          combined.add(item);
        }
      }
    }

    addUnique(photonResults);
    addUnique(nominatimResults);
    return combined;
  }

  _LocationSearchResult? _parseNominatimItem(Map<String, dynamic> item) {
    final lat = double.tryParse(item['lat']?.toString() ?? '');
    final lon = double.tryParse(item['lon']?.toString() ?? '');
    if (lat == null || lon == null) return null;

    final displayName = item['display_name']?.toString() ?? '';
    String title = (item['name']?.toString() ?? '').trim();

    String subtitle = '';
    if (item['address'] is Map) {
      final addr = Map<String, dynamic>.from(item['address'] as Map);

      if (title.isEmpty) {
        title = (addr['amenity'] ??
                    addr['building'] ??
                    addr['shop'] ??
                    addr['tourism'] ??
                    addr['leisure'] ??
                    addr['office'] ??
                    addr['neighbourhood'] ??
                    addr['suburb'] ??
                    addr['road'])
                ?.toString()
                .trim() ??
            '';
      }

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
        if (city.isNotEmpty) {
          _detectedCity = city;
        }
      }

      final rawProvince = (addr['state'] ?? addr['province'])?.toString().trim();
      String? province = rawProvince;

      final areaList = <String>[];
      void addPart(String? part) {
        if (part == null || part.trim().isEmpty) return;
        final p = part.trim();
        if (p.toLowerCase() == title.toLowerCase()) return;
        if (city != null && p.toLowerCase() == city.toLowerCase()) return;
        if (province != null && p.toLowerCase() == province.toLowerCase()) {
          return;
        }
        for (final existing in areaList) {
          if (existing.toLowerCase() == p.toLowerCase() ||
              existing.toLowerCase().contains(p.toLowerCase())) {
            return;
          }
        }
        areaList.add(p);
      }

      addPart(addr['neighbourhood']?.toString());
      addPart(addr['suburb']?.toString());
      addPart(addr['quarter']?.toString());
      addPart(addr['residential']?.toString());
      addPart(addr['housing_estate']?.toString());
      if (areaList.isEmpty) {
        addPart(addr['road']?.toString());
        addPart(addr['hamlet']?.toString());
      }

      final subArea = areaList.take(2).join(', ');

      final subtitleParts = <String>[];
      if (subArea.isNotEmpty) {
        subtitleParts.add(subArea);
      }
      if (city != null && city.isNotEmpty) {
        final cLower = city.toLowerCase();
        if (!subtitleParts.any((p) => p.toLowerCase().contains(cLower))) {
          subtitleParts.add(city);
        }
      }
      if (province != null && province.isNotEmpty) {
        final prLower = province.toLowerCase();
        if (!subtitleParts.any((p) => p.toLowerCase().contains(prLower))) {
          subtitleParts.add(province);
        }
      }

      if (subtitleParts.isNotEmpty) {
        subtitle = subtitleParts.join(', ');
      }
    }

    if (title.isEmpty) {
      final parts = displayName.split(',');
      title = parts.first.trim();
      if (subtitle.isEmpty && parts.length > 1) {
        subtitle = parts
            .skip(1)
            .take(3)
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .join(', ');
      }
    }

    if (subtitle.isEmpty && displayName.isNotEmpty) {
      subtitle = displayName;
    }

    final fullDisplayName = (title.isNotEmpty &&
            subtitle.isNotEmpty &&
            !title.toLowerCase().contains(subtitle.toLowerCase()) &&
            !subtitle.toLowerCase().contains(title.toLowerCase()))
        ? '$title, $subtitle'
        : (title.isNotEmpty ? title : displayName);

    return _LocationSearchResult(
      title: title,
      subtitle: subtitle,
      fullDisplayName: fullDisplayName,
      latitude: lat,
      longitude: lon,
    );
  }

  Future<void> _performSearch(String rawQuery) async {
    _debounceTimer?.cancel();
    final query = rawQuery.trim();
    if (query.isEmpty) {
      if (mounted) {
        setState(() {
          _suggestions = [];
          _isSearching = false;
          _showNoResults = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isSearching = true;
        _showNoResults = false;
      });
    }

    try {
      final expandedQuery = _expandQuery(query);
      List<_LocationSearchResult> results =
          await _fetchHybridPlaces(expandedQuery);

      final queryLower = expandedQuery.toLowerCase();
      final hasCity = queryLower.contains('lahore') ||
          queryLower.contains('karachi') ||
          queryLower.contains('islamabad') ||
          queryLower.contains('rawalpindi') ||
          queryLower.contains('faisalabad') ||
          queryLower.contains('multan') ||
          queryLower.contains('peshawar') ||
          queryLower.contains('quetta') ||
          queryLower.contains('sialkot') ||
          queryLower.contains('gujranwala');

      if (results.length < 2 && !hasCity) {
        final retryCity = _detectedCity.isNotEmpty ? _detectedCity : 'Lahore';
        final retryQuery = '$expandedQuery, $retryCity';
        final retryResults = await _fetchHybridPlaces(retryQuery);
        for (final item in retryResults) {
          final alreadyPresent = results.any((existing) {
            final latDiff = (existing.latitude - item.latitude).abs();
            final lonDiff = (existing.longitude - item.longitude).abs();
            return latDiff < 0.002 && lonDiff < 0.002;
          });
          if (!alreadyPresent) {
            results.add(item);
          }
        }
      }

      // Quick-select area instant fallback
      final rawQueryLower = query.toLowerCase();
      final localMatches = _quickAreas.where((a) {
        return a.name.toLowerCase().contains(rawQueryLower) ||
            a.fullName.toLowerCase().contains(rawQueryLower);
      });
      for (final match in localMatches) {
        if (!results.any((r) =>
            (r.latitude - match.latitude).abs() < 0.005 &&
            (r.longitude - match.longitude).abs() < 0.005)) {
          results.add(
            _LocationSearchResult(
              title: match.name,
              subtitle: match.fullName,
              fullDisplayName: match.fullName,
              latitude: match.latitude,
              longitude: match.longitude,
            ),
          );
        }
      }

      const distance = Distance();
      results.sort((a, b) {
        final distA = distance.distance(
          _selectedPoint,
          LatLng(a.latitude, a.longitude),
        );
        final distB = distance.distance(
          _selectedPoint,
          LatLng(b.latitude, b.longitude),
        );
        return distA.compareTo(distB);
      });

      if (mounted) {
        setState(() {
          _suggestions = results;
          _showNoResults = results.isEmpty;
        });
      }
    } catch (e) {
      debugPrint('Nominatim search error: $e');
      final queryLower = query.toLowerCase();
      final localFallbacks = _quickAreas
          .where((a) {
            return a.name.toLowerCase().contains(queryLower) ||
                a.fullName.toLowerCase().contains(queryLower);
          })
          .map((match) => _LocationSearchResult(
                title: match.name,
                subtitle: match.fullName,
                fullDisplayName: match.fullName,
                latitude: match.latitude,
                longitude: match.longitude,
              ))
          .toList();

      if (mounted) {
        setState(() {
          _suggestions = localFallbacks;
          _showNoResults = localFallbacks.isEmpty;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSearching = false);
      }
    }
  }

  void _selectCustomLandmark() {
    _debounceTimer?.cancel();
    final typedText = _labelController.text.trim();
    if (typedText.isEmpty) return;

    setState(() {
      _suggestions = [];
      _isSearching = false;
      _showNoResults = false;
      _extractCityFromAddress(typedText);
    });
    widget.onLocationChanged(
        _selectedPoint.latitude, _selectedPoint.longitude, typedText);
    FocusScope.of(context).unfocus();
  }

  void _selectSuggestion(_LocationSearchResult suggestion) {
    _debounceTimer?.cancel();
    final newPoint = LatLng(suggestion.latitude, suggestion.longitude);
    setState(() {
      _selectedPoint = newPoint;
      _suggestions = [];
      _isSearching = false;
      _showNoResults = false;
      _labelController.text = suggestion.fullDisplayName;
      _extractCityFromAddress(suggestion.fullDisplayName);
    });
    _mapController.move(newPoint, 14);
    widget.onLocationChanged(
        newPoint.latitude, newPoint.longitude, suggestion.fullDisplayName);
    FocusScope.of(context).unfocus();
  }

  void _selectQuickArea(_QuickArea area) {
    _debounceTimer?.cancel();
    final newPoint = LatLng(area.latitude, area.longitude);
    setState(() {
      _selectedPoint = newPoint;
      _suggestions = [];
      _isSearching = false;
      _showNoResults = false;
      _labelController.text = area.fullName;
      _extractCityFromAddress(area.fullName);
    });
    _mapController.move(newPoint, 14);
    widget.onLocationChanged(
        newPoint.latitude, newPoint.longitude, area.fullName);
    FocusScope.of(context).unfocus();
  }

  void _clearSearch() {
    _debounceTimer?.cancel();
    _labelController.clear();
    setState(() {
      _suggestions = [];
      _isSearching = false;
      _showNoResults = false;
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _labelController.removeListener(_onLabelChanged);
    _labelController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _reverseGeocodePoint(LatLng point) async {
    if (!mounted) return;
    setState(() => _isGeocoding = true);
    try {
      final addr = await CurrentLocation()
          .reverseGeocode(point.latitude, point.longitude);
      if (mounted && addr.trim().isNotEmpty) {
        setState(() {
          _labelController.text = addr.trim();
          _extractCityFromAddress(addr.trim());
        });
        widget.onLocationChanged(point.latitude, point.longitude, addr.trim());
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isGeocoding = false);
    }
  }

  Future<void> _useCurrentLocation() async {
    if (_isLocating || !widget.enabled) return;
    _debounceTimer?.cancel();
    setState(() {
      _isLocating = true;
      _suggestions = [];
      _showNoResults = false;
    });
    try {
      final pos = await CurrentLocation()
          .getCurrentPosition()
          .timeout(const Duration(seconds: 4));
      final newPoint = LatLng(pos.latitude, pos.longitude);
      if (!mounted) return;
      setState(() {
        _selectedPoint = newPoint;
      });
      _mapController.move(newPoint, 14);
      await _reverseGeocodePoint(newPoint);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Could not fetch current GPS location. Defaulting to Lahore coordinates.'),
          duration: Duration(seconds: 2),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.brown.shade200, width: 1.2),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on, size: 20, color: amber),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  widget.title,
                  maxLines: 2,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: espresso,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: espresso.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed:
                    (!widget.enabled || _isLocating) ? null : _useCurrentLocation,
                icon: _isLocating
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CupertinoActivityIndicator(
                            radius: 7, color: Color(0xFF3E2723)),
                      )
                    : const Icon(Icons.my_location, size: 15, color: amber),
                label: Text(
                  _isLocating ? 'Locating...' : 'Use My GPS',
                  style: const TextStyle(
                      fontSize: 12,
                      color: espresso,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Area / Landmark interactive search text field
          TextFormField(
            controller: _labelController,
            enabled: widget.enabled,
            onChanged: _onSearchQueryChanged,
            onFieldSubmitted: (query) => _performSearch(query),
            validator: widget.validateNonEmpty
                ? (v) => (v == null || v.trim().isEmpty)
                    ? widget.emptyValidationMessage
                    : null
                : null,
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              prefixIcon: const Icon(Icons.place_outlined,
                  size: 18, color: Colors.black45),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isSearching || _isGeocoding)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CupertinoActivityIndicator(
                            radius: 7, color: espresso),
                      ),
                    ),
                  if (widget.enabled && _labelController.text.trim().isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.close,
                          size: 18, color: Colors.black45),
                      tooltip: 'Clear',
                      splashRadius: 18,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 30, minHeight: 30),
                      onPressed: _clearSearch,
                    ),
                  if (widget.enabled)
                    IconButton(
                      icon: const Icon(Icons.search, size: 20, color: espresso),
                      tooltip: 'Search location',
                      splashRadius: 18,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 34, minHeight: 34),
                      onPressed: () => _performSearch(_labelController.text),
                    ),
                  const SizedBox(width: 4),
                ],
              ),
              hintText: widget.searchHint,
              hintStyle: const TextStyle(fontSize: 13, color: Colors.black38),
              labelText: widget.searchLabel,
              labelStyle: const TextStyle(fontSize: 13, color: espresso),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide(color: Colors.brown.shade200),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide(color: Colors.brown.shade200),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: const BorderSide(color: amber, width: 1.5),
              ),
            ),
            style: const TextStyle(fontSize: 13, color: Colors.black87),
          ),

          // Dropdown suggestion card directly beneath the input field
          if (_suggestions.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              constraints: const BoxConstraints(maxHeight: 200),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: amber.withValues(alpha: 0.5), width: 1.2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A3D1B00),
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: cream,
                      borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(13)),
                      border: Border(
                          bottom: BorderSide(color: Colors.brown.shade100)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.travel_explore, size: 14, color: amber),
                            SizedBox(width: 6),
                            Text(
                              'Matching Places (tap to select)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: espresso,
                              ),
                            ),
                          ],
                        ),
                        InkWell(
                          onTap: () => setState(() => _suggestions = []),
                          borderRadius: BorderRadius.circular(12),
                          child: const Padding(
                            padding: EdgeInsets.all(2),
                            child: Icon(Icons.close,
                                size: 16, color: Colors.black45),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: _suggestions.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: Colors.brown.shade50),
                      itemBuilder: (context, index) {
                        final item = _suggestions[index];
                        return InkWell(
                          onTap: () => _selectSuggestion(item),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 2, right: 8),
                                  child: Icon(Icons.location_on,
                                      size: 16, color: amber),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: espresso,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (item.subtitle.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          item.subtitle,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (_labelController.text.trim().isNotEmpty) ...[
                    Divider(height: 1, color: Colors.brown.shade100),
                    InkWell(
                      onTap: _selectCustomLandmark,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: amber.withValues(alpha: 0.08),
                          borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(13)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.pin_drop, size: 16, color: amber),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    const TextSpan(
                                      text: 'Use ',
                                      style: TextStyle(
                                          fontSize: 12, color: espresso),
                                    ),
                                    TextSpan(
                                      text:
                                          '"${_labelController.text.trim()}"',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: espresso,
                                      ),
                                    ),
                                    const TextSpan(
                                      text: ' at current map pin',
                                      style: TextStyle(
                                          fontSize: 12, color: espresso),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Icon(Icons.chevron_right,
                                size: 16, color: amber),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          // No matching places found hint
          if (_showNoResults &&
              _suggestions.isEmpty &&
              !_isSearching &&
              _labelController.text.trim().length >= 2) ...[
            const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border:
                    Border.all(color: amber.withValues(alpha: 0.5), width: 1.2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A3D1B00),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        Icon(Icons.location_off_outlined,
                            size: 16, color: espresso.withValues(alpha: 0.7)),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'No matching places found. You can use your custom landmark or tap the map to pin.',
                            style: TextStyle(fontSize: 12, color: espresso),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: Colors.brown.shade100),
                  InkWell(
                    onTap: _selectCustomLandmark,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: amber.withValues(alpha: 0.08),
                        borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(11)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.pin_drop, size: 16, color: amber),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  const TextSpan(
                                    text: 'Use ',
                                    style: TextStyle(
                                        fontSize: 12, color: espresso),
                                  ),
                                  TextSpan(
                                    text: '"${_labelController.text.trim()}"',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: espresso,
                                    ),
                                  ),
                                  const TextSpan(
                                    text: ' at current map pin',
                                    style: TextStyle(
                                        fontSize: 12, color: espresso),
                                  ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(Icons.chevron_right,
                              size: 16, color: amber),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 8),

          // Quick-select area chips
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.near_me,
                      size: 12, color: espresso.withValues(alpha: 0.7)),
                  const SizedBox(width: 4),
                  Text(
                    'Quick areas:',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: espresso.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
              ..._quickAreas.map((area) {
                final isSelected =
                    (_selectedPoint.latitude - area.latitude).abs() < 0.005 &&
                        (_selectedPoint.longitude - area.longitude).abs() <
                            0.005;
                return ActionChip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                  backgroundColor: isSelected ? amber : Colors.white,
                  side: BorderSide(
                    color: isSelected ? amber : Colors.brown.shade200,
                    width: 1,
                  ),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  label: Text(
                    area.name,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected ? Colors.white : espresso,
                    ),
                  ),
                  onPressed: widget.enabled ? () => _selectQuickArea(area) : null,
                );
              }),
            ],
          ),
          const SizedBox(height: 10),

          // Map preview & pin picker
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 190,
              width: double.infinity,
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _selectedPoint,
                      initialZoom: 13,
                      onTap: widget.enabled
                          ? (_, point) {
                              setState(() {
                                _selectedPoint = point;
                                _suggestions = [];
                                _showNoResults = false;
                              });
                              _reverseGeocodePoint(point);
                            }
                          : null,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.petadoption.app',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _selectedPoint,
                            width: 44,
                            height: 44,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    color: espresso,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: amber, width: 2),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black26,
                                        blurRadius: 4,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(Icons.pets,
                                      color: Colors.white, size: 16),
                                ),
                                const Icon(Icons.arrow_drop_down,
                                    color: espresso, size: 18),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.brown.shade200),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.touch_app, size: 13, color: amber),
                          SizedBox(width: 4),
                          Text(
                            'Tap map to fine-tune pin',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: espresso),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),

          // Coordinates indicator
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Coordinates: ${_selectedPoint.latitude.toStringAsFixed(4)}, ${_selectedPoint.longitude.toStringAsFixed(4)}',
                style: const TextStyle(
                    fontSize: 11,
                    color: Colors.black54,
                    fontWeight: FontWeight.w500),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                tooltip: 'Recenter Pin',
                onPressed: () => _mapController.move(_selectedPoint, 14),
                icon: const Icon(Icons.center_focus_strong,
                    size: 16, color: espresso),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
