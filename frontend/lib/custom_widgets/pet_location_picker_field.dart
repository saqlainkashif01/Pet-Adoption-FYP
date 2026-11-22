import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../helpers/current_location.dart';

class PetLocationPickerField extends StatefulWidget {
  final double? initialLatitude;
  final double? initialLongitude;
  final String? initialLabel;
  final void Function(double latitude, double longitude, String locationLabel) onLocationChanged;

  const PetLocationPickerField({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
    this.initialLabel,
    required this.onLocationChanged,
  });

  @override
  State<PetLocationPickerField> createState() => _PetLocationPickerFieldState();
}

class _PetLocationPickerFieldState extends State<PetLocationPickerField> {
  static const Color espresso = Color(0xFF3D1B00);
  static const Color amber = Color(0xFFFF7700);
  static const Color cream = Color(0xFFFFF8EE);

  late LatLng _selectedPoint;
  late final MapController _mapController;
  late final TextEditingController _labelController;
  bool _isLocating = false;
  bool _isGeocoding = false;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _selectedPoint = (widget.initialLatitude != null && widget.initialLongitude != null)
        ? LatLng(widget.initialLatitude!, widget.initialLongitude!)
        : const LatLng(31.5204, 74.3587); // Lahore default

    _labelController = TextEditingController(text: widget.initialLabel ?? '');
    _labelController.addListener(_onLabelChanged);

    // If initial label is empty, try reverse geocoding the initial point
    if (_labelController.text.trim().isEmpty) {
      _reverseGeocodePoint(_selectedPoint);
    } else {
      widget.onLocationChanged(
        _selectedPoint.latitude,
        _selectedPoint.longitude,
        _labelController.text.trim(),
      );
    }
  }

  void _onLabelChanged() {
    widget.onLocationChanged(
      _selectedPoint.latitude,
      _selectedPoint.longitude,
      _labelController.text.trim(),
    );
  }

  @override
  void dispose() {
    _labelController.removeListener(_onLabelChanged);
    _labelController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _reverseGeocodePoint(LatLng point) async {
    if (!mounted) return;
    setState(() => _isGeocoding = true);
    try {
      final addr = await CurrentLocation().reverseGeocode(point.latitude, point.longitude);
      if (mounted && addr.trim().isNotEmpty) {
        setState(() {
          _labelController.text = addr.trim();
        });
        widget.onLocationChanged(point.latitude, point.longitude, addr.trim());
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isGeocoding = false);
    }
  }

  Future<void> _useCurrentLocation() async {
    if (_isLocating) return;
    setState(() => _isLocating = true);
    try {
      final pos = await CurrentLocation().getCurrentPosition().timeout(const Duration(seconds: 4));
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
          content: Text('Could not fetch current GPS location. Defaulting to Lahore coordinates.'),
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.location_on, size: 20, color: amber),
                  SizedBox(width: 6),
                  Text(
                    'Listing Location & Map Pin',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: espresso,
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: espresso.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: _isLocating ? null : _useCurrentLocation,
                icon: _isLocating
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CupertinoActivityIndicator(radius: 7, color: Color(0xFF3E2723)),
                      )
                    : const Icon(Icons.my_location, size: 15, color: amber),
                label: Text(
                  _isLocating ? 'Locating...' : 'Use My GPS',
                  style: const TextStyle(fontSize: 12, color: espresso, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Area / Landmark text field
          TextFormField(
            controller: _labelController,
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              prefixIcon: const Icon(Icons.place_outlined, size: 18, color: Colors.black45),
              suffixIcon: _isGeocoding
                  ? const Padding(
                      padding: EdgeInsets.all(10),
                      child: SizedBox(
                        width: 14,
                        height: 14,
                        child: CupertinoActivityIndicator(radius: 7, color: Color(0xFF3E2723)),
                      ),
                    )
                  : null,
              hintText: 'e.g. Johar Town, Lahore',
              hintStyle: const TextStyle(fontSize: 13, color: Colors.black38),
              labelText: 'Area / Landmark',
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
                      onTap: (_, point) {
                        setState(() => _selectedPoint = point);
                        _reverseGeocodePoint(point);
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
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
                                  child: const Icon(Icons.pets, color: Colors.white, size: 16),
                                ),
                                const Icon(Icons.arrow_drop_down, color: espresso, size: 18),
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
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: espresso),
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
                style: const TextStyle(fontSize: 11, color: Colors.black54, fontWeight: FontWeight.w500),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                tooltip: 'Recenter Pin',
                onPressed: () => _mapController.move(_selectedPoint, 14),
                icon: const Icon(Icons.center_focus_strong, size: 16, color: espresso),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
