import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../helpers/current_location.dart';
import '../helpers/pakistan_locations.dart';
import 'app_back_button.dart';
import 'dart:convert';
import '../helpers/locator.dart';
import '../services/http_service.dart';
import '../services/dialog_service.dart';

class OSMMapPickerScreen extends StatefulWidget {
  final double longitude, latitude;
  final String? initialAddress;
  final TileProvider? tileProvider;
  const OSMMapPickerScreen(
      {super.key,
      required this.longitude,
      required this.latitude,
      this.initialAddress,
      this.tileProvider});
  @override
  State<OSMMapPickerScreen> createState() => _OSMMapPickerScreenState();
}

class _OSMMapPickerScreenState extends State<OSMMapPickerScreen> {
  final map = MapController();
  late LatLng selected;
  late final TextEditingController address;
  String? city;
  bool locating = false, ready = false, tileError = false;
  bool searching = false, reverseGeocoding = false;
  List<Map<String, dynamic>> results = [];
  String? searchError;
  String? searchedAddress;

  bool isCoordinateLabel(String text) {
    final trimmed = text.trim();
    return RegExp(r'^-?\d+(\.\d+)?,\s*-?\d+(\.\d+)?$').hasMatch(trimmed) ||
        trimmed == coordinateLabel(selected);
  }

  Future<String?> reverseGeocodePoint(LatLng point) async {
    if (!mounted) return null;
    setState(() => reverseGeocoding = true);
    try {
      final formatted = await CurrentLocation()
          .reverseGeocode(point.latitude, point.longitude);
      if (mounted && formatted.trim().isNotEmpty) {
        setState(() {
          address.text = formatted.trim();
          searchedAddress = address.text;
        });
        return formatted.trim();
      }
    } catch (e) {
      debugPrint('Reverse geocode failed: $e');
    } finally {
      if (mounted) setState(() => reverseGeocoding = false);
    }
    return null;
  }
  Future<void> search() async {
    final query = address.text.trim();
    if (query.length < 3 || searching) return;
    FocusScope.of(context).unfocus();
    setState(() {
      searching = true;
      searchError = null;
      results = [];
    });
    try {
      final response = await locator<HttpService>()
          .getData('api/locations/search?q=${Uri.encodeQueryComponent(query)}');
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (data['success'] != true) {
        throw StateError(data['message'] ?? 'Place search failed');
      }
      final matches = (data['data'] as List).cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        results = matches;
        searchError = matches.isEmpty
            ? 'No matching places found. Add the city name or tap the map.'
            : null;
      });
      if (matches.isNotEmpty) selectResult(matches.first);
    } catch (error) {
      if (mounted) {
        setState(() =>
            searchError = error.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  void selectResult(Map<String, dynamic> result) {
    city = null;
    choose(
        LatLng((result['latitude'] as num).toDouble(),
            (result['longitude'] as num).toDouble()),
        label: result['address'] as String);
  }

  @override
  void initState() {
    super.initState();
    selected = validCoordinates(widget.latitude, widget.longitude) &&
            (widget.latitude != 0 || widget.longitude != 0)
        ? LatLng(widget.latitude, widget.longitude)
        : pakistanCities['Lahore']!;
    final initial = widget.initialAddress?.trim();
    if (initial != null && initial.isNotEmpty && !isCoordinateLabel(initial)) {
      address = TextEditingController(text: initial);
    } else {
      address = TextEditingController(text: coordinateLabel(selected));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        reverseGeocodePoint(selected);
      });
    }
    searchedAddress = address.text;
  }

  @override
  void dispose() {
    address.dispose();
    map.dispose();
    super.dispose();
  }

  Future<void> choose(LatLng point,
      {String? label, bool move = true, bool reverseGeocode = false}) async {
    setState(() {
      selected = point;
      address.text = label ?? coordinateLabel(point);
      searchedAddress = address.text;
    });
    if (move && ready) map.move(point, 13);
    if (reverseGeocode || label == null) {
      await reverseGeocodePoint(point);
    }
  }

  Future<void> locate() async {
    setState(() => locating = true);
    try {
      final position = await CurrentLocation().getCurrentPosition();
      if (mounted) {
        await choose(LatLng(position.latitude, position.longitude),
            reverseGeocode: true);
      }
    } catch (_) {
      if (mounted) {
        locator<IDialogService>().showCustomPetDialog(
            'Location permission or GPS is unavailable. Select a Pakistan city or tap the map.');
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            leading: const AppBackButton(),
            title: const Text('Select meetup location')),
        body: SafeArea(
            child: Column(children: [
          Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                DropdownButtonFormField<String>(
                  initialValue: city,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Pakistan city', border: OutlineInputBorder()),
                  items: pakistanCities.keys
                      .map((name) =>
                          DropdownMenuItem(value: name, child: Text(name)))
                      .toList(),
                  onChanged: (name) {
                    if (name != null) {
                      city = name;
                      choose(pakistanCities[name]!, label: '$name, Pakistan');
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                    controller: address,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => search(),
                    maxLength: 255,
                    decoration: InputDecoration(
                        suffixIcon: reverseGeocoding
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: Padding(
                                  padding: EdgeInsets.all(12),
                                  child: CupertinoActivityIndicator(
                                    radius: 9,
                                    color: Color(0xFF3E2723),
                                  ),
                                ),
                              )
                            : IconButton(
                                tooltip: 'Search this place',
                                onPressed: searching ? null : search,
                                icon: searching
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CupertinoActivityIndicator(
                                          radius: 9,
                                          color: Color(0xFF3E2723),
                                        ),
                                      )
                                    : const Icon(Icons.search)),
                        labelText: 'Meeting place / address',
                        hintText: 'Enter an exact public meeting place',
                        border: OutlineInputBorder())),
                if (searchError != null)
                  Text(searchError!, style: const TextStyle(color: Colors.red)),
                if (results.isNotEmpty)
                  ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 120),
                      child: Material(
                          child: ListView(shrinkWrap: true, children: [
                        for (final result in results)
                          ListTile(
                              dense: true,
                              title: Text(result['address'] as String,
                                  maxLines: 2, overflow: TextOverflow.ellipsis),
                              onTap: () => selectResult(result))
                      ]))),
                const Text(
                    'Enter a place and press Search/Enter to move the pin. Select a result or tap to refine the meeting point.'),
              ])),
          Expanded(
              child: Stack(children: [
            FlutterMap(
                mapController: map,
                options: MapOptions(
                    initialCenter: selected,
                    initialZoom: 13,
                    onMapReady: () => ready = true,
                    onTap: (_, point) {
                      city = null;
                      choose(point, move: false, reverseGeocode: true);
                    }),
                children: [
                  TileLayer(
                      tileProvider: widget.tileProvider,
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.petadoption.app',
                      errorTileCallback: (_, __, ___) {
                        if (mounted && !tileError) {
                          setState(() => tileError = true);
                        }
                      }),
                  MarkerLayer(markers: [
                    Marker(
                        point: selected,
                        width: 48,
                        height: 48,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => reverseGeocodePoint(selected),
                          child: const Icon(Icons.location_pin,
                              color: Colors.red, size: 48),
                        ))
                  ]),
                  const RichAttributionWidget(attributions: [
                    TextSourceAttribution('OpenStreetMap contributors')
                  ]),
                ]),
            if (tileError)
              const Positioned(
                  top: 8,
                  left: 8,
                  right: 8,
                  child: Card(
                      child: Padding(
                          padding: EdgeInsets.all(8),
                          child: Text(
                              'Map tiles could not load. City selection, coordinates and address entry still work.')))),
            Positioned(
                right: 12,
                bottom: 36,
                child: FloatingActionButton.small(
                    heroTag: 'meetup-location',
                    onPressed: locating ? null : locate,
                    tooltip: 'Use my location',
                    child: locating
                        ? const CupertinoActivityIndicator(
                            radius: 10,
                            color: Color(0xFF3E2723),
                          )
                        : const Icon(Icons.my_location))),
          ])),
          Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Text(coordinateLabel(selected)),
                const SizedBox(height: 8),
                SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                        icon: const Icon(Icons.check),
                        label: const Text('Confirm location'),
                        onPressed: searching || reverseGeocoding
                            ? null
                            : () async {
                                if (address.text.trim() != searchedAddress &&
                                    address.text.trim().length >= 3) {
                                  await search();
                                  return;
                                }
                                var label = address.text.trim();
                                if (label.isEmpty || isCoordinateLabel(label)) {
                                  final geocoded =
                                      await reverseGeocodePoint(selected);
                                  label = geocoded ??
                                      (label.isNotEmpty
                                          ? label
                                          : coordinateLabel(selected));
                                }
                                if (label.isEmpty) {
                                  locator<IDialogService>().showCustomPetDialog(
                                      'Enter the meeting place or address');
                                  return;
                                }
                                if (!context.mounted) return;
                                Navigator.pop(context, {
                                  'latitude': selected.latitude,
                                  'longitude': selected.longitude,
                                  'address': label
                                });
                              })),
              ])),
        ])),
      );
}
