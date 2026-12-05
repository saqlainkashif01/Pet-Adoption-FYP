import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../custom_widgets/admin_ui.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../helpers/locator.dart';
import '../../services/dialog_service.dart';
import '../../services/http_service.dart';

class NgoAdminView extends StatefulWidget {
  const NgoAdminView({super.key});

  @override
  State<NgoAdminView> createState() => _NgoAdminViewState();
}

class _NgoAdminViewState extends State<NgoAdminView> {
  static const List<String> _filters = ['All', 'Pending', 'Verified', 'Rejected'];

  HttpService get _httpService => locator<HttpService>();
  IDialogService get _dialogService => locator<IDialogService>();

  final TextEditingController _searchController = TextEditingController();

  List<dynamic> _ngos = [];
  bool _isLoading = true;
  bool _isProcessing = false;
  String? _errorMessage;
  String _selectedFilter = 'All';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _fetchNgos();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchNgos() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await _httpService.getData('api/admin/ngos');
      final body = jsonDecode(res.body);
      if (body['success'] == true) {
        if (mounted) {
          setState(() {
            _ngos = (body['data'] as List? ?? []);
          });
        }
      } else {
        throw StateError(body['message'] ?? 'Failed to load NGO registrations');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<dynamic> get _filteredNgos {
    return _ngos.where((item) {
      final status =
          (item['verification_status'] ?? 'Pending').toString().toLowerCase();
      if (_selectedFilter != 'All' &&
          status != _selectedFilter.toLowerCase()) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final orgName = (item['org_name'] ?? '').toString().toLowerCase();
        final name = (item['name'] ?? '').toString().toLowerCase();
        final regNumber =
            (item['registration_number'] ?? '').toString().toLowerCase();
        final email = (item['email'] ?? '').toString().toLowerCase();
        if (!orgName.contains(_searchQuery) &&
            !name.contains(_searchQuery) &&
            !regNumber.contains(_searchQuery) &&
            !email.contains(_searchQuery)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  Future<void> _updateVerificationStatus(dynamic ngo, String targetStatus) async {
    if (_isProcessing) return;

    final ngoId = ngo['user_id'];
    final shelterName = ngo['org_name'] ?? ngo['name'] ?? 'Shelter';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          targetStatus == 'Verified'
              ? 'Approve Animal Shelter?'
              : 'Reject Animal Shelter?',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        content: Text(
          targetStatus == 'Verified'
              ? 'Are you sure you want to approve "$shelterName"? This grants authority to claim and rescue stray animals.'
              : 'Are you sure you want to reject "$shelterName"? They will not be able to claim stray animals.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: targetStatus == 'Verified'
                  ? Colors.green.shade800
                  : Colors.red.shade800,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(targetStatus == 'Verified' ? 'Approve' : 'Reject'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isProcessing = true);
    try {
      final res = await _httpService.patchData(
        'api/admin/verify-ngo/$ngoId',
        {'status': targetStatus},
      );
      final body = jsonDecode(res.body);
      if (body['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                targetStatus == 'Verified'
                    ? 'Shelter "$shelterName" has been verified!'
                    : 'Shelter "$shelterName" has been rejected.',
              ),
              backgroundColor:
                  targetStatus == 'Verified' ? Colors.green : Colors.red,
            ),
          );
        }
        await _fetchNgos();
      } else {
        throw StateError(body['message'] ?? 'Operation failed');
      }
    } catch (e) {
      if (mounted) {
        _dialogService.showCustomPetDialog(e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _showCertificateDialog(String? imageUrl, String shelterName) {
    if (imageUrl == null || imageUrl.isEmpty) {
      _dialogService
          .showCustomPetDialog('No certificate image uploaded for this shelter.');
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: const BoxDecoration(
                color: AdminTheme.espressoDark,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.verified,
                    color: AdminTheme.amberAccent,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Certificate: $shelterName',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 20),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
            ),
            InteractiveViewer(
              panEnabled: true,
              boundaryMargin: const EdgeInsets.all(20),
              minScale: 0.8,
              maxScale: 4.0,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.65,
                ),
                child: AppNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.contain,
                  errorWidget: (_, __, ___) => SizedBox(
                    height: 200,
                    child: _buildNoImageBox(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredNgos;

    return Scaffold(
      backgroundColor: AdminTheme.bgCream,
      body: Column(
        children: [
          AdminHeader(
            title: 'NGO & Shelter Approvals',
            onBack: () => Navigator.of(context).pop(),
            onRefresh: _isProcessing ? null : _fetchNgos,
          ),
          AdminSearchBar(
            controller: _searchController,
            onChanged: (val) =>
                setState(() => _searchQuery = val.trim().toLowerCase()),
            onClear: () => setState(() => _searchQuery = ''),
            hintText: 'Search NGO or registration number...',
          ),
          AdminFilterChips(
            options: _filters,
            selected: _selectedFilter,
            onSelected: (f) => setState(() => _selectedFilter = f),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CupertinoActivityIndicator(
                      radius: 16,
                      color: AdminTheme.espressoDark,
                    ),
                  )
                : _errorMessage != null
                    ? _buildErrorView()
                    : filtered.isEmpty
                        ? _buildEmptyView()
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) =>
                                _buildNgoCard(filtered[index]),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildNgoCard(dynamic ngo) {
    final shelterName =
        (ngo['org_name'] ?? ngo['name'] ?? 'Unnamed Shelter').toString();
    final regNumber = (ngo['registration_number'] ?? 'Not Provided').toString();
    final repName = (ngo['name'] ?? 'N/A').toString();
    final email = (ngo['email'] ?? 'N/A').toString();
    final phone = (ngo['phone_number'] ?? 'N/A').toString();
    final docUrl = ngo['verification_doc_url']?.toString();
    final status = (ngo['verification_status'] ?? 'Pending').toString();
    final statusLower = status.toLowerCase();
    final int missedClaimsCount =
        int.tryParse((ngo['missed_claims_count'] ?? 0).toString()) ?? 0;

    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AdminTheme.bgCream,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AdminTheme.cardBorder, width: 1),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.apartment_rounded,
                  color: AdminTheme.espressoDark,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shelterName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AdminTheme.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Reg: $regNumber',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AdminTheme.textMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AdminStatusBadge(label: status),
            ],
          ),
          const SizedBox(height: 12),
          _buildMetaRow('Rep', repName),
          const SizedBox(height: 4),
          _buildMetaRow('Email', email),
          const SizedBox(height: 4),
          _buildMetaRow('Phone', phone),
          if (missedClaimsCount > 0) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.orange.shade300, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 15,
                    color: Colors.deepOrange.shade800,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'Unfulfilled Claims: $missedClaimsCount',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.deepOrange.shade800,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          _buildDocThumbnail(
            label: 'Registration Certificate',
            imageUrl: docUrl,
            shelterName: shelterName,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (statusLower != 'rejected')
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        side: BorderSide(color: Colors.red.shade300),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _isProcessing
                          ? null
                          : () => _updateVerificationStatus(ngo, 'Rejected'),
                      child: const Text(
                        'Reject',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              if (statusLower != 'rejected' && statusLower != 'verified')
                const SizedBox(width: 10),
              if (statusLower != 'verified')
                Expanded(
                  child: SizedBox(
                    height: 38,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AdminTheme.espressoDark,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _isProcessing
                          ? null
                          : () => _updateVerificationStatus(ngo, 'Verified'),
                      child: const Text(
                        'Approve',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetaRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: ',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AdminTheme.textMuted,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              color: AdminTheme.textMuted,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildDocThumbnail({
    required String label,
    required String? imageUrl,
    required String shelterName,
  }) {
    final hasUrl = imageUrl != null && imageUrl.trim().isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: hasUrl
              ? () => _showCertificateDialog(imageUrl, shelterName)
              : null,
          child: Container(
            width: 72,
            height: 56,
            decoration: BoxDecoration(
              color: AdminTheme.bgCream,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AdminTheme.cardBorder, width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasUrl
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      AppNetworkImage(
                        imageUrl: imageUrl,
                        width: 72,
                        height: 56,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => _buildNoImageBox(),
                      ),
                      Positioned(
                        right: 3,
                        bottom: 3,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.black45,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Icon(
                            Icons.zoom_in,
                            color: Colors.white,
                            size: 12,
                          ),
                        ),
                      ),
                    ],
                  )
                : _buildNoImageBox(),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            color: AdminTheme.textMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildNoImageBox() {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.badge_outlined, size: 18, color: AdminTheme.textMuted),
        SizedBox(height: 2),
        Text(
          'No Image',
          style: TextStyle(
            fontSize: 9.5,
            color: AdminTheme.textMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.domain_disabled,
            size: 48,
            color: AdminTheme.textMuted.withValues(alpha: 0.45),
          ),
          const SizedBox(height: 12),
          Text(
            _selectedFilter == 'All'
                ? 'No registered animal shelters or NGOs yet.'
                : 'No $_selectedFilter animal shelters found.',
            style: const TextStyle(color: AdminTheme.textMuted, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 44, color: Colors.red),
            const SizedBox(height: 12),
            Text(
              _errorMessage ?? 'An error occurred',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AdminTheme.textPrimary),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AdminTheme.espressoDark,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _fetchNgos,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
