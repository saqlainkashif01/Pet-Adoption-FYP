import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

class PetLocationMapCard extends StatefulWidget {
  final double? latitude;
  final double? longitude;
  final String? locationLabel;
  final double? distanceKm;

  const PetLocationMapCard({
    super.key,
    this.latitude,
    this.longitude,
    this.locationLabel,
    this.distanceKm,
  });

  @override
  State<PetLocationMapCard> createState() => _PetLocationMapCardState();
}

class _PetLocationMapCardState extends State<PetLocationMapCard> {
  static const Color espresso = Color(0xFF3D1B00);
  static const Color amber = Color(0xFFFF7700);
  static const Color cream = Color(0xFFFFF8EE);

  late final MapController _mapController;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _openInMaps() async {
    if (widget.latitude == null || widget.longitude == null) return;
    final lat = widget.latitude!;
    final lng = widget.longitude!;
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final hasCoords = widget.latitude != null && widget.longitude != null;
    final areaText = (widget.locationLabel != null && widget.locationLabel!.trim().isNotEmpty)
        ? widget.locationLabel!.trim()
        : 'Location not provided';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.brown.shade200, width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: amber.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.location_on, color: amber, size: 20),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Location & Distance',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: espresso,
                  ),
                ),
              ),
              if (widget.distanceKm != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: amber.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: amber.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.near_me, size: 12, color: Color(0xFFD35400)),
                      const SizedBox(width: 4),
                      Text(
                        '${widget.distanceKm!.toStringAsFixed(1)} km away from you',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFD35400),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // Area / Landmark description
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.place_outlined, size: 16, color: Colors.black45),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  areaText,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.black87,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Map Preview (or legacy text fallback)
          if (hasCoords) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 180,
                width: double.infinity,
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: LatLng(widget.latitude!, widget.longitude!),
                        initialZoom: 14,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.petadoption.app',
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: LatLng(widget.latitude!, widget.longitude!),
                              width: 44,
                              height: 44,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: espresso,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: amber, width: 2),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black38,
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
                      bottom: 8,
                      right: 8,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            elevation: 2,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => _mapController.move(
                                LatLng(widget.latitude!, widget.longitude!),
                                14,
                              ),
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(Icons.center_focus_strong, size: 18, color: espresso),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Material(
                            color: espresso,
                            borderRadius: BorderRadius.circular(8),
                            elevation: 2,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: _openInMaps,
                              child: const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.open_in_new, size: 14, color: amber),
                                    SizedBox(width: 4),
                                    Text(
                                      'Open in Maps',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Coordinates: ${widget.latitude!.toStringAsFixed(4)}, ${widget.longitude!.toStringAsFixed(4)}',
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cream,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.brown.shade200),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: Colors.brown),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Exact GPS map pin was not provided for this pet listing.',
                      style: TextStyle(fontSize: 12, color: Colors.brown),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
