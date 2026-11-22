import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../custom_widgets/app_back_button.dart';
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
  HttpService get _httpService => locator<HttpService>();
  IDialogService get _dialogService => locator<IDialogService>();

  List<dynamic> _ngos = [];
  bool _isLoading = true;
  bool _isProcessing = false;
  String? _errorMessage;
  String _selectedFilter = 'All';

  static const Color espresso = Color(0xFF3D1B00);
  static const Color amber = Color(0xFFFF7700);

  @override
  void initState() {
    super.initState();
    _fetchNgos();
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
    if (_selectedFilter == 'All') return _ngos;
    return _ngos.where((item) {
      final status = (item['verification_status'] ?? 'Pending').toString().toLowerCase();
      return status == _selectedFilter.toLowerCase();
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
              backgroundColor: targetStatus == 'Verified' ? Colors.green.shade800 : Colors.red.shade800,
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
              backgroundColor: targetStatus == 'Verified' ? Colors.green : Colors.red,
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
      _dialogService.showCustomPetDialog('No certificate image uploaded for this shelter.');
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
                color: espresso,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified, color: amber, size: 20),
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
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: espresso,
        leading: const AppBackButton(color: Colors.white),
        title: const Text(
          'NGO & Shelter Approvals',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _isProcessing ? null : _fetchNgos,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildFilterChips(),
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CupertinoActivityIndicator(
                      radius: 16,
                      color: Color(0xFF3E2723),
                    ),
                  )
                : _errorMessage != null
                    ? _buildErrorView()
                    : _filteredNgos.isEmpty
                        ? _buildEmptyView()
                        : ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: _filteredNgos.length,
                            itemBuilder: (context, index) {
                              return _buildNgoCard(_filteredNgos[index]);
                            },
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    final filters = ['All', 'Pending', 'Verified', 'Rejected'];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: filters.map((f) {
          final isSelected = _selectedFilter == f;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: Text(
                f,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.black87,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              selected: isSelected,
              selectedColor: espresso,
              backgroundColor: Colors.grey.shade200,
              showCheckmark: false,
              onSelected: (_) {
                setState(() => _selectedFilter = f);
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildNgoCard(dynamic ngo) {
    final shelterName = ngo['org_name'] ?? ngo['name'] ?? 'Unnamed Shelter';
    final regNumber = ngo['registration_number'] ?? 'Not Provided';
    final repName = ngo['name'] ?? 'N/A';
    final email = ngo['email'] ?? 'N/A';
    final phone = ngo['phone_number'] ?? 'N/A';
    final docUrl = ngo['verification_doc_url']?.toString();
    final status = (ngo['verification_status'] ?? 'Pending').toString();
    final statusLower = status.toLowerCase();

    Color statusBg = Colors.amber.shade100;
    Color statusFg = Colors.amber.shade900;
    if (statusLower == 'verified') {
      statusBg = Colors.green.shade100;
      statusFg = Colors.green.shade800;
    } else if (statusLower == 'rejected') {
      statusBg = Colors.red.shade100;
      statusFg = Colors.red.shade800;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.apartment_rounded, color: espresso, size: 26),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        shelterName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: espresso,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.badge_outlined, size: 14, color: Colors.black54),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Reg: $regNumber',
                              style: const TextStyle(fontSize: 12, color: Colors.black87),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: statusFg,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Rep: $repName', style: const TextStyle(fontSize: 12, color: Colors.black87)),
                      const SizedBox(height: 2),
                      Text('Email: $email', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                      const SizedBox(height: 2),
                      Text('Phone: $phone', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ],
                  ),
                ),
                if (docUrl != null && docUrl.isNotEmpty)
                  GestureDetector(
                    onTap: () => _showCertificateDialog(docUrl, shelterName),
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          AppNetworkImage(imageUrl: docUrl, fit: BoxFit.cover),
                          Container(
                            color: Colors.black26,
                            alignment: Alignment.center,
                            child: const Icon(Icons.zoom_in, color: Colors.white, size: 22),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: const Text('No Doc', style: TextStyle(fontSize: 10, color: Colors.black54)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (docUrl != null && docUrl.isNotEmpty) ...[
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: espresso,
                      side: const BorderSide(color: espresso),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.visibility, size: 14),
                    label: const Text('Certificate', style: TextStyle(fontSize: 12)),
                    onPressed: () => _showCertificateDialog(docUrl, shelterName),
                  ),
                  const Spacer(),
                ] else
                  const Spacer(),
                if (statusLower != 'rejected') ...[
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade800,
                      side: BorderSide(color: Colors.red.shade300),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _isProcessing
                        ? null
                        : () => _updateVerificationStatus(ngo, 'Rejected'),
                    child: const Text('Reject', style: TextStyle(fontSize: 12)),
                  ),
                  const SizedBox(width: 8),
                ],
                if (statusLower != 'verified')
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green.shade800,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _isProcessing
                        ? null
                        : () => _updateVerificationStatus(ngo, 'Verified'),
                    child: const Text('Approve', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.domain_disabled, size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            _selectedFilter == 'All'
                ? 'No registered animal shelters or NGOs yet.'
                : 'No $_selectedFilter animal shelters found.',
            style: const TextStyle(color: Colors.black54, fontSize: 14),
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
              style: const TextStyle(color: Colors.black87),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: espresso),
              onPressed: _fetchNgos,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
