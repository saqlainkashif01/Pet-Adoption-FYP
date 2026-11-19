import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../custom_widgets/app_back_button.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../custom_widgets/pet_match_loader.dart';
import 'welfare_checkup_model.dart';
import 'welfare_service.dart';

class PostAdoptionCheckupScreen extends StatefulWidget {
  const PostAdoptionCheckupScreen({super.key});

  @override
  State<PostAdoptionCheckupScreen> createState() => _PostAdoptionCheckupScreenState();
}

class _PostAdoptionCheckupScreenState extends State<PostAdoptionCheckupScreen> {
  final WelfareService _welfareService = WelfareService();
  bool _isLoading = true;
  List<WelfareCheckup> _checkups = [];

  static const Color espresso = Color(0xFF3D1B00);
  static const Color darkBrown = Color(0xFF5D1F00);
  static const Color amber = Color(0xFFFF9B04);
  static const Color warmAmber = Color(0xFFFF7700);
  static const Color creamBg = Color(0xFFFDFBF7);

  @override
  void initState() {
    super.initState();
    _loadCheckups();
  }

  Future<void> _loadCheckups() async {
    setState(() => _isLoading = true);
    final list = await _welfareService.fetchMyCheckups();
    if (mounted) {
      setState(() {
        _checkups = list;
        _isLoading = false;
      });
    }
  }

  void _openSubmitSheet(WelfareCheckup checkup) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _CheckupSubmissionSheet(
        checkup: checkup,
        welfareService: _welfareService,
        onSuccess: (updated) {
          Navigator.pop(ctx);
          _loadCheckups();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: darkBrown,
              content: Row(
                children: [
                  const Icon(Icons.check_circle, color: amber),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Check-in submitted! Visual Match: ${updated.matchPercentage} (${updated.aiVerificationStatus}) • Risk: ${updated.riskScore}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              duration: const Duration(seconds: 4),
            ),
          );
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
          'Post-Adoption Check-Ins',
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
            onPressed: _loadCheckups,
          ),
        ],
      ),
      body: _isLoading
          ? const PetMatchLoader(message: 'Loading scheduled welfare checkups...')
          : RefreshIndicator(
              color: darkBrown,
              onRefresh: _loadCheckups,
              child: _checkups.isEmpty
                  ? _buildEmptyState()
                  : ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      children: [
                        _buildHeroBanner(),
                        const SizedBox(height: 16),
                        ..._checkups.map((checkup) => _buildCheckupCard(checkup)),
                        const SizedBox(height: 24),
                        _buildDisclaimerBox(),
                      ],
                    ),
            ),
    );
  }

  Widget _buildHeroBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [espresso, warmAmber],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: espresso.withOpacity(0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.verified_outlined, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'AI Welfare & Re-Identification',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Complete your scheduled 7-day and 30-day post-adoption check-ins. Our visual AI confirms your pet\'s identity via Cosine Similarity and tracks adaptation welfare.',
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return ListView(
      children: [
        const SizedBox(height: 80),
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.pets, size: 64, color: darkBrown.withOpacity(0.3)),
              const SizedBox(height: 16),
              const Text(
                'No Welfare Check-Ins Scheduled',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: darkBrown,
                ),
              ),
              const SizedBox(height: 8),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  'Once an adoption handover is finalized, your 7-Day and 30-Day welfare check-ins will automatically appear here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.black54),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCheckupCard(WelfareCheckup checkup) {
    final bool isDone = checkup.isSubmitted || checkup.isVerified || checkup.isFlagged;
    final String petTitle = checkup.petName != null && checkup.petName!.isNotEmpty
        ? checkup.petName!
        : 'Adopted Pet';
    final String breedText = checkup.petBreed ?? checkup.petCategory ?? 'Pet';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: checkup.isFlagged
              ? Colors.red.shade300
              : checkup.isVerified
                  ? Colors.green.shade300
                  : Colors.black12,
          width: checkup.isFlagged || checkup.isVerified ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: Milestone Badge & Status Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: darkBrown.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        checkup.milestoneLabel,
                        style: const TextStyle(
                          color: darkBrown,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    if (checkup.isOverdue && !isDone) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.shade300),
                        ),
                        child: Text(
                          'Overdue (${checkup.daysOverdue}d)',
                          style: TextStyle(
                            color: Colors.red.shade800,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: checkup.statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        checkup.isVerified
                            ? Icons.check_circle
                            : checkup.isFlagged
                                ? Icons.flag
                                : checkup.isSubmitted
                                    ? Icons.hourglass_top
                                    : Icons.schedule,
                        size: 13,
                        color: checkup.statusColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        checkup.status,
                        style: TextStyle(
                          color: checkup.statusColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Pet Info Row
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 50,
                    height: 50,
                    color: Colors.grey.shade200,
                    child: checkup.baselinePhotoUrl != null && checkup.baselinePhotoUrl!.isNotEmpty
                        ? AppNetworkImage(imageUrl: checkup.baselinePhotoUrl!, fit: BoxFit.cover)
                        : const Icon(Icons.pets, color: darkBrown, size: 28),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        petTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: darkBrown,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        breedText,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Due Date',
                      style: TextStyle(fontSize: 11, color: Colors.black45),
                    ),
                    Text(
                      '${checkup.dueDate.year}-${checkup.dueDate.month.toString().padLeft(2, '0')}-${checkup.dueDate.day.toString().padLeft(2, '0')}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: darkBrown,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),

            // If Submitted / Verified / Flagged: show results
            if (isDone) ...[
              const Divider(height: 1, color: Colors.black12),
              const SizedBox(height: 12),
              // Results Header
              Row(
                children: [
                  // Photo Thumbnail
                  if (checkup.photoUrl != null && checkup.photoUrl!.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 60,
                        height: 60,
                        color: Colors.grey.shade200,
                        child: AppNetworkImage(imageUrl: checkup.photoUrl!, fit: BoxFit.cover),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // AI Identity Match Pill
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: checkup.aiVerificationColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'AI Match: ${checkup.matchPercentage}',
                                style: TextStyle(
                                  color: checkup.aiVerificationColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Risk Pill
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: checkup.riskColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.shield_outlined, size: 12, color: checkup.riskColor),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${checkup.riskScore} Risk',
                                    style: TextStyle(
                                      color: checkup.riskColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          checkup.aiVerificationStatus,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: checkup.aiVerificationColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (checkup.healthStatus != null && checkup.healthStatus!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.favorite, size: 16, color: warmAmber),
                    const SizedBox(width: 6),
                    Text(
                      'Reported Health: ',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: darkBrown),
                    ),
                    Expanded(
                      child: Text(
                        checkup.healthStatus!,
                        style: const TextStyle(fontSize: 12, color: Colors.black87),
                      ),
                    ),
                  ],
                ),
              ],
              if (checkup.adopterNotes != null && checkup.adopterNotes!.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: creamBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.black12),
                  ),
                  child: Text(
                    'Notes: "${checkup.adopterNotes}"',
                    style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: Colors.black87),
                  ),
                ),
              ],
            ] else ...[
              // Action Button to Submit Check-in
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _openSubmitSheet(checkup),
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: Text('Submit ${checkup.milestoneLabel}'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: darkBrown,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDisclaimerBox() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: darkBrown.withOpacity(0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: darkBrown.withOpacity(0.1)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: darkBrown),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'PetMatch AI visual verification computes image similarity for identity verification purposes only and does not substitute professional veterinary medicine. Always consult a veterinarian for health issues.',
              style: TextStyle(fontSize: 11, color: Colors.black54, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckupSubmissionSheet extends StatefulWidget {
  final WelfareCheckup checkup;
  final WelfareService welfareService;
  final ValueChanged<WelfareCheckup> onSuccess;

  const _CheckupSubmissionSheet({
    required this.checkup,
    required this.welfareService,
    required this.onSuccess,
  });

  @override
  State<_CheckupSubmissionSheet> createState() => _CheckupSubmissionSheetState();
}

class _CheckupSubmissionSheetState extends State<_CheckupSubmissionSheet> {
  final TextEditingController _notesController = TextEditingController();
  String _selectedHealth = 'Healthy & Settled';
  Uint8List? _imageBytes;
  String? _imagePath;
  bool _isSubmitting = false;
  String? _errorMessage;

  static const Color darkBrown = Color(0xFF5D1F00);
  static const Color amber = Color(0xFFFF9B04);

  final List<String> _healthOptions = [
    'Healthy & Settled',
    'Behavioral Adjustment',
    'Needs Vet Attention',
  ];

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(source: source, maxWidth: 1024, maxHeight: 1024, imageQuality: 85);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      setState(() {
        _imageBytes = bytes;
        _imagePath = picked.path;
        _errorMessage = null;
      });
    } catch (e) {
      setState(() => _errorMessage = 'Failed to select image: $e');
    }
  }

  Future<void> _submit() async {
    if (_imageBytes == null && (_imagePath == null || _imagePath!.isEmpty)) {
      setState(() => _errorMessage = 'Please take or choose a photo of your pet');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final updated = await widget.welfareService.submitCheckup(
      checkupId: widget.checkup.id,
      healthStatus: _selectedHealth,
      adopterNotes: _notesController.text.trim(),
      imageBytes: _imageBytes,
      imagePath: _imagePath,
    );

    if (mounted) {
      setState(() => _isSubmitting = false);
      if (updated != null) {
        widget.onSuccess(updated);
      } else {
        setState(() => _errorMessage = 'Submission failed. Please check connection and try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.checkup.milestoneLabel,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: darkBrown,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Upload a clear current photo of ${widget.checkup.petName ?? "your pet"} to verify identity and record adaptation status.',
              style: const TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 16),

            // Photo picker / preview box
            Center(
              child: GestureDetector(
                onTap: () => _pickImage(ImageSource.gallery),
                child: Container(
                  width: double.infinity,
                  height: 180,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _imageBytes != null ? amber : Colors.black12,
                      width: _imageBytes != null ? 2 : 1,
                    ),
                  ),
                  child: _imageBytes != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.memory(_imageBytes!, fit: BoxFit.cover),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_a_photo, size: 40, color: darkBrown.withOpacity(0.5)),
                            const SizedBox(height: 8),
                            const Text(
                              'Tap to select pet check-in photo',
                              style: TextStyle(color: darkBrown, fontWeight: FontWeight.w600, fontSize: 13),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'JPEG, PNG or WebP',
                              style: TextStyle(color: Colors.black45, fontSize: 11),
                            ),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Camera / Gallery Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt, size: 16),
                    label: const Text('Camera'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: darkBrown,
                      side: const BorderSide(color: darkBrown),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library, size: 16),
                    label: const Text('Gallery'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: darkBrown,
                      side: const BorderSide(color: darkBrown),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Health Status Selection
            const Text(
              'How is your pet adjusting? (Self-Reported Health)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: darkBrown),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: _healthOptions.map((opt) {
                final isSelected = _selectedHealth == opt;
                return ChoiceChip(
                  label: Text(opt),
                  selected: isSelected,
                  selectedColor: amber.withOpacity(0.25),
                  labelStyle: TextStyle(
                    color: isSelected ? darkBrown : Colors.black87,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 12,
                  ),
                  onSelected: (val) {
                    if (val) setState(() => _selectedHealth = opt);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Adopter Notes
            const Text(
              'Notes on diet, mood, & behavior (Optional)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: darkBrown),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'e.g. Eating well, playful, finished puppy vaccination round...',
                hintStyle: const TextStyle(fontSize: 13, color: Colors.black38),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),

            if (_errorMessage != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ],
            const SizedBox(height: 16),

            if (_isSubmitting)
              const PetMatchLoader(message: 'Extracting 1280-D features & running Cosine Similarity...')
            else
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('Submit AI Welfare Check-In'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: darkBrown,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
