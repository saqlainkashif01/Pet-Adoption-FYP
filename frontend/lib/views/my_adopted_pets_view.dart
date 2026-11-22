import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:petadoption/custom_widgets/app_network_image.dart';
import 'package:petadoption/screens/adoptions/adoption_service.dart';
import 'package:petadoption/screens/adoptions/my_adoption_model.dart';
import 'package:petadoption/screens/adoptions/my_adoptions_screen.dart';
import 'package:petadoption/screens/welfare/post_adoption_checkup_screen.dart';

class MyAdoptedPetsView extends StatefulWidget {
  final VoidCallback? onExplore;

  const MyAdoptedPetsView({
    super.key,
    this.onExplore,
  });

  @override
  State<MyAdoptedPetsView> createState() => _MyAdoptedPetsViewState();
}

class _MyAdoptedPetsViewState extends State<MyAdoptedPetsView> {
  final AdoptionService _adoptionService = AdoptionService();
  bool _isLoading = true;
  List<MyAdoptionItem> _adoptedPets = [];

  // Theme Palette
  static const Color espresso = Color(0xFF3D1B00);
  static const Color darkBrown = Color(0xFF5D1F00);
  static const Color amber = Color(0xFFFF9B04);
  static const Color warmAmber = Color(0xFFFF7700);

  final Gradient appBarGradient = const LinearGradient(
    colors: [Color(0xFF3D1B00), Color(0xFFFF7700)],
  );

  @override
  void initState() {
    super.initState();
    _loadAdoptedPets();
  }

  Future<void> _loadAdoptedPets() async {
    setState(() => _isLoading = true);
    final all = await _adoptionService.fetchMyAdoptions();
    if (mounted) {
      setState(() {
        _adoptedPets = all.where((item) => item.isCompleted).toList();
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
      _loadAdoptedPets();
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
    return Column(
      children: [
        // Gradient Header
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            gradient: appBarGradient,
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(30),
              bottomRight: Radius.circular(30),
            ),
          ),
          child: const Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.pets,
                  color: Colors.white,
                  size: 28,
                ),
                SizedBox(width: 8),
                Text(
                  'My Adopted Pets',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Body: Loading, Empty, or List
        Expanded(
          child: _isLoading
              ? const Center(
                  child: CupertinoActivityIndicator(
                    radius: 16,
                    color: espresso,
                  ),
                )
              : RefreshIndicator(
                  color: darkBrown,
                  onRefresh: _loadAdoptedPets,
                  child: _adoptedPets.isEmpty
                      ? _buildEmptyState()
                      : ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          itemCount: _adoptedPets.length,
                          itemBuilder: (context, index) {
                            final pet = _adoptedPets[index];
                            return _buildAdoptedPetCard(pet);
                          },
                        ),
                ),
        ),
      ],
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
                color: const Color(0xfff6c85f).withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.pets,
                size: 64,
                color: Color(0xFF532406),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No adopted pets yet',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF3E2723),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Explore available pets and complete an adoption to welcome your companion home.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.black54,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 22),
            ElevatedButton.icon(
              onPressed: () {
                if (widget.onExplore != null) {
                  widget.onExplore!();
                }
              },
              icon: const Icon(Icons.search, size: 20),
              label: const Text(
                'Explore Pets',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF532406),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                    horizontal: 28, vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdoptedPetCard(MyAdoptionItem item) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 2.5,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showAdoptionSummary(item),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Photo
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: item.imageUrl.isNotEmpty
                        ? AppNetworkImage(
                            imageUrl: item.imageUrl,
                            width: 85,
                            height: 85,
                            fit: BoxFit.cover,
                            placeholder: (_, __) => Container(
                              width: 85,
                              height: 85,
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.pets, color: Colors.grey),
                            ),
                            errorWidget: (_, __, ___) => Image.asset(
                              'assets/images/nopet.png',
                              width: 85,
                              height: 85,
                              fit: BoxFit.cover,
                            ),
                          )
                        : Image.asset(
                            'assets/images/nopet.png',
                            width: 85,
                            height: 85,
                            fit: BoxFit.cover,
                          ),
                  ),
                  const SizedBox(width: 14),

                  // Name, Status Badge, Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF3E2723),
                                ),
                              ),
                            ),
                            // Clean Status Badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F5E9),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                    color: const Color(0xFFA5D6A7)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.verified,
                                      size: 12, color: Color(0xFF2E7D32)),
                                  SizedBox(width: 4),
                                  Text(
                                    'Adopted',
                                    style: TextStyle(
                                      color: Color(0xFF2E7D32),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),

                        // Breed & species subtitle
                        Text(
                          item.species.isNotEmpty
                              ? '${item.breed} • ${item.species}'
                              : item.breed,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (item.formattedHandoverDate != null) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.event_available,
                                  size: 13, color: Colors.grey.shade600),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  item.formattedHandoverDate!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade700,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (item.locationLabel.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(Icons.location_on_outlined,
                                  size: 12, color: Colors.black45),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  item.locationLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.black54,
                                  ),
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

              // Pending Welfare Check-In Banner
              if (item.postAdoptionCheckinPending) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: amber.withValues(alpha: 0.4)),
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

              const SizedBox(height: 10),
              const Divider(height: 1),
              const SizedBox(height: 6),

              // Bottom Actions: Welfare check-in + Info
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _showAdoptionSummary(item),
                    icon: const Icon(Icons.info_outline, size: 16),
                    label: const Text('Summary'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF532406),
                      side: const BorderSide(color: Color(0xFF532406)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _openCheckupScreen,
                    icon: const Icon(Icons.health_and_safety_outlined, size: 16),
                    label: const Text('Welfare Check-In'),
                    style: FilledButton.styleFrom(
                      backgroundColor: item.postAdoptionCheckinPending
                          ? warmAmber
                          : const Color(0xFF532406),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
