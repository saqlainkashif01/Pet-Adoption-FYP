import 'package:flutter/material.dart';
import '../../custom_widgets/app_back_button.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../custom_widgets/pet_match_loader.dart';
import '../../helpers/locator.dart';
import '../../models/pet_return_model.dart';
import '../../services/pet_return_service.dart';
import '../pet_return/request_return_screen.dart';
import '../pet_return/return_status_tracker_screen.dart';
import '../welfare/post_adoption_checkup_screen.dart';
import 'adoption_service.dart';
import 'my_adoption_model.dart';

class MyAdoptionsScreen extends StatefulWidget {
  const MyAdoptionsScreen({super.key});

  @override
  State<MyAdoptionsScreen> createState() => _MyAdoptionsScreenState();
}

class _MyAdoptionsScreenState extends State<MyAdoptionsScreen> {
  final AdoptionService _adoptionService = AdoptionService();
  final PetReturnService _returnService = locator<PetReturnService>();
  bool _isLoading = true;
  List<MyAdoptionItem> _adoptions = [];
  Map<int, PetReturnRequest> _activeReturnRequests = {};

  // Theme Palette
  static const Color espresso = Color(0xFF3D1B00);
  static const Color darkBrown = Color(0xFF5D1F00);
  static const Color amber = Color(0xFFFF9B04);
  static const Color warmAmber = Color(0xFFFF7700);
  static const Color creamBg = Color(0xFFFDFBF7);

  @override
  void initState() {
    super.initState();
    _loadAdoptions();
  }

  Future<void> _loadAdoptions() async {
    setState(() => _isLoading = true);
    final adoptionsFuture = _adoptionService.fetchMyAdoptions();
    final returnsFuture = _returnService.fetchMyRequests();

    final results = await Future.wait([adoptionsFuture, returnsFuture]);
    final list = results[0] as List<MyAdoptionItem>;
    final returns = results[1] as List<PetReturnRequest>;

    final activeMap = <int, PetReturnRequest>{};
    for (final r in returns) {
      if (r.isActive) activeMap[r.petId] = r;
    }

    if (mounted) {
      setState(() {
        _adoptions = list;
        _activeReturnRequests = activeMap;
        _isLoading = false;
      });
    }
  }

  void _openCheckupScreen() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const PostAdoptionCheckupScreen(),
      ),
    );
    if (mounted) {
      _loadAdoptions();
    }
  }

  void _showAdoptionSummary(MyAdoptionItem item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AdoptionSummarySheet(
        item: item,
        onNavigateCheckup: () {
          Navigator.pop(ctx);
          _openCheckupScreen();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: creamBg,
      appBar: AppBar(
        backgroundColor: espresso,
        elevation: 0,
        leading: const AppBackButton(color: Colors.white),
        title: const Text(
          'My Adoptions',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            tooltip: 'Refresh',
            onPressed: _loadAdoptions,
          ),
        ],
      ),
      body: _isLoading
          ? const PetMatchLoader(message: 'Loading your adoptions...')
          : RefreshIndicator(
              color: darkBrown,
              onRefresh: _loadAdoptions,
              child: _adoptions.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 16),
                      itemCount: _adoptions.length,
                      itemBuilder: (context, index) {
                        final item = _adoptions[index];
                        return _buildAdoptionCard(item);
                      },
                    ),
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: warmAmber.withOpacity(0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.pets, size: 64, color: darkBrown),
            ),
            const SizedBox(height: 24),
            const Text(
              'No adoptions yet — explore recommended pets to find your companion!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: darkBrown,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.search, color: Colors.white),
              label: const Text(
                'Explore Pets',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: darkBrown,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdoptionCard(MyAdoptionItem item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: item.postAdoptionCheckinPending
              ? amber.withOpacity(0.6)
              : Colors.grey.shade200,
          width: item.postAdoptionCheckinPending ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: espresso.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _showAdoptionSummary(item),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Image + Details + Status Pill
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Pet Photo
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 80,
                        height: 80,
                        child: item.imageUrl.isNotEmpty
                            ? AppNetworkImage(
                                imageUrl: item.imageUrl,
                                fit: BoxFit.cover,
                              )
                            : Container(
                                color: const Color(0xFFF0EAE1),
                                child: const Icon(Icons.pets,
                                    color: darkBrown, size: 36),
                              ),
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Pet Info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.name,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: espresso,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              _buildStatusPill(item),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.species.isNotEmpty
                                ? '${item.breed} • ${item.species}'
                                : item.breed,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (item.formattedHandoverDate != null) ...[
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(Icons.event_available,
                                    size: 14, color: Colors.grey.shade600),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    item.formattedHandoverDate!,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (item.locationLabel.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(Icons.location_on_outlined,
                                    size: 14, color: Colors.grey.shade600),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    item.locationLabel,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),

                // Pending Check-In Notice Banner
                if (item.isCompleted && item.postAdoptionCheckinPending) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: amber.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: amber.withOpacity(0.4)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded,
                            color: warmAmber, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item.pendingMilestone != null
                                ? 'Post-Adoption Check-In Due: ${item.pendingMilestone}'
                                : 'Post-Adoption Welfare Check-In is due!',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: darkBrown,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // Action Bar for Completed Adoptions
                if (item.isCompleted) ...[
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _openCheckupScreen,
                        icon: const Icon(Icons.health_and_safety_outlined,
                            size: 16, color: Colors.white),
                        label: const Text(
                          'Welfare Check-In',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: item.postAdoptionCheckinPending
                              ? warmAmber
                              : darkBrown,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          elevation: 0,
                        ),
                      ),
                      if (_activeReturnRequests.containsKey(item.petId)) ...[
                        ElevatedButton.icon(
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ReturnStatusTrackerScreen(
                                  initialRequest:
                                      _activeReturnRequests[item.petId],
                                ),
                              ),
                            );
                            _loadAdoptions();
                          },
                          icon: const Icon(Icons.timeline, size: 16),
                          label: const Text(
                            'Track Return / Rehoming',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                _activeReturnRequests[item.petId]!.statusColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ] else ...[
                        OutlinedButton.icon(
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => RequestReturnScreen(
                                  petId: item.petId,
                                  originalAdoptionId:
                                      item.adoptionId ?? item.meetupId,
                                  petName: item.name,
                                  species: item.species,
                                  breed: item.breed,
                                  age: item.age,
                                  gender: item.gender,
                                  petImage: item.imageUrl,
                                  description: item.description,
                                  locationLabel: item.locationLabel,
                                ),
                              ),
                            );
                            _loadAdoptions();
                          },
                          icon: const Icon(Icons.assignment_return_outlined,
                              size: 16),
                          label: const Text(
                            'Request Return / Rehoming',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: darkBrown,
                            side: const BorderSide(color: darkBrown),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ],
                      IconButton(
                        onPressed: () => _showAdoptionSummary(item),
                        icon: const Icon(Icons.info_outline, color: darkBrown),
                        tooltip: 'View Summary',
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusPill(MyAdoptionItem item) {
    if (item.isCompleted && _activeReturnRequests.containsKey(item.petId)) {
      final req = _activeReturnRequests[item.petId]!;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: req.statusColor.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: req.statusColor.withOpacity(0.6)),
        ),
        child: Text(
          req.isReturnToDonor
              ? 'Return: ${req.status}'
              : 'Rehoming: ${req.status}',
          style: TextStyle(
            color: req.statusColor,
            fontWeight: FontWeight.bold,
            fontSize: 10,
          ),
        ),
      );
    }

    Color bgColor;
    Color textColor;
    Color borderColor;
    IconData iconData;

    if (item.isCompleted) {
      bgColor = const Color(0xFFE8F5E9);
      textColor = const Color(0xFF2E7D32);
      borderColor = const Color(0xFFA5D6A7);
      iconData = Icons.verified;
    } else if (item.isApprovedMeetup) {
      bgColor = const Color(0xFFE3F2FD);
      textColor = const Color(0xFF1565C0);
      borderColor = const Color(0xFF90CAF9);
      iconData = Icons.calendar_today;
    } else if (item.isRejected) {
      bgColor = const Color(0xFFFFEBEE);
      textColor = const Color(0xFFC62828);
      borderColor = const Color(0xFFEF9A9A);
      iconData = Icons.cancel_outlined;
    } else {
      bgColor = const Color(0xFFFFF3E0);
      textColor = const Color(0xFFE65100);
      borderColor = const Color(0xFFFFCC80);
      iconData = Icons.hourglass_top;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconData, size: 12, color: textColor),
          const SizedBox(width: 4),
          Text(
            item.statusPillLabel,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class AdoptionSummarySheet extends StatelessWidget {
  final MyAdoptionItem item;
  final VoidCallback onNavigateCheckup;

  const AdoptionSummarySheet({
    super.key,
    required this.item,
    required this.onNavigateCheckup,
  });

  static const Color espresso = Color(0xFF3D1B00);
  static const Color darkBrown = Color(0xFF5D1F00);
  static const Color amber = Color(0xFFFF9B04);
  static const Color warmAmber = Color(0xFFFF7700);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Title Row
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 72,
                      height: 72,
                      child: item.imageUrl.isNotEmpty
                          ? AppNetworkImage(
                              imageUrl: item.imageUrl,
                              fit: BoxFit.cover,
                            )
                          : Container(
                              color: const Color(0xFFF0EAE1),
                              child: const Icon(Icons.pets,
                                  color: darkBrown, size: 32),
                            ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: espresso,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${item.breed} • ${item.species}',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: item.isCompleted
                                ? const Color(0xFFE8F5E9)
                                : const Color(0xFFFFF3E0),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.status,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: item.isCompleted
                                  ? const Color(0xFF2E7D32)
                                  : const Color(0xFFE65100),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),

              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 12),

              // Overview Section
              const Text(
                'Adoption & Pet Details',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: darkBrown,
                ),
              ),
              const SizedBox(height: 10),
              _buildDetailTile(
                  'Age & Gender',
                  '${item.age.isNotEmpty ? item.age : "N/A"} • ${item.gender.isNotEmpty ? item.gender : "N/A"}',
                  Icons.info_outline),
              if (item.formattedHandoverDate != null)
                _buildDetailTile('Handover / Meetup Time',
                    item.formattedHandoverDate!, Icons.event),
              if (item.locationLabel.isNotEmpty)
                _buildDetailTile(
                    'Location', item.locationLabel, Icons.location_on_outlined),
              if (item.description.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text(
                  'Description',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: espresso,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.description,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade700,
                    height: 1.4,
                  ),
                ),
              ],

              // Post-Adoption Checkup Section
              if (item.isCompleted) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: item.postAdoptionCheckinPending
                        ? amber.withOpacity(0.12)
                        : const Color(0xFFF9F9F9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: item.postAdoptionCheckinPending
                          ? amber.withOpacity(0.5)
                          : Colors.grey.shade200,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            item.postAdoptionCheckinPending
                                ? Icons.notification_important
                                : Icons.health_and_safety,
                            color: item.postAdoptionCheckinPending
                                ? warmAmber
                                : darkBrown,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            item.postAdoptionCheckinPending
                                ? 'Welfare Check-In Required'
                                : 'Post-Adoption Welfare Check-Ins',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: darkBrown,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.postAdoptionCheckinPending
                            ? (item.pendingMilestone != null
                                ? 'Your ${item.pendingMilestone} is pending photo submission and AI verification.'
                                : 'A scheduled check-in is pending submission.')
                            : 'Welfare checkups track settling progress with AI breed & feature verification.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: onNavigateCheckup,
                          icon: const Icon(Icons.camera_alt_outlined,
                              size: 16, color: Colors.white),
                          label: Text(
                            item.postAdoptionCheckinPending
                                ? 'Complete Welfare Check-In'
                                : 'View Welfare Check-Ins',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: item.postAdoptionCheckinPending
                                ? warmAmber
                                : darkBrown,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: darkBrown,
                    side: BorderSide(color: Colors.grey.shade300),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailTile(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: espresso,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
