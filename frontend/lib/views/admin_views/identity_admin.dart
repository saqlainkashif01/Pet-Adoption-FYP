import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../custom_widgets/admin_ui.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../helpers/locator.dart';
import '../../services/dialog_service.dart';
import '../../services/http_service.dart';

class IdentityAdminPage extends StatefulWidget {
  const IdentityAdminPage({super.key});

  @override
  State<IdentityAdminPage> createState() => _IdentityAdminPageState();
}

class _IdentityAdminPageState extends State<IdentityAdminPage> {
  static const List<String> _filters = ['All', 'Pending', 'Approved', 'Rejected'];

  final TextEditingController _searchController = TextEditingController();

  List<dynamic> rows = [];
  bool loading = true;
  bool busy = false;
  String? error;
  String _selectedFilter = 'All';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final res =
          await locator<HttpService>().getData('api/user-verifications');
      final body = jsonDecode(res.body);
      if (body['success'] != true) {
        throw StateError(body['message'] ?? 'Could not load identities');
      }
      if (mounted) setState(() => rows = body['data'] as List);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  List<Map<String, dynamic>> get _filteredRows {
    return rows
        .map((raw) => Map<String, dynamic>.from(raw as Map))
        .where((row) {
      final status =
          (row['verification_status'] ?? 'Pending').toString().toLowerCase();
      if (_selectedFilter != 'All' &&
          status != _selectedFilter.toLowerCase()) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final name = (row['user_name'] ?? '').toString().toLowerCase();
        final role = (row['user_role'] ?? '').toString().toLowerCase();
        final cnic = (row['cnic_number'] ?? '').toString().toLowerCase();
        final address = (row['address'] ?? '').toString().toLowerCase();
        if (!name.contains(_searchQuery) &&
            !role.contains(_searchQuery) &&
            !cnic.contains(_searchQuery) &&
            !address.contains(_searchQuery)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  Future<void> review(Map<String, dynamic> row, bool approved) async {
    if (busy) return;
    final controller = TextEditingController();
    final route = DialogRoute<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          approved ? 'Approve this identity?' : 'Reject this identity?',
        ),
        content: approved
            ? const Text(
                'Check both CNIC sides and the submitted address before approving.',
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: controller,
                    maxLength: 500,
                    maxLines: 3,
                    minLines: 1,
                    decoration: const InputDecoration(
                      labelText: 'Rejection reason',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final quickReason in const [
                        'Blurry / unreadable CNIC',
                        'Not a valid CNIC document',
                        'CNIC front & back missing',
                        'Name or CNIC mismatch',
                      ])
                        ActionChip(
                          label: Text(
                            quickReason,
                            style: const TextStyle(fontSize: 12),
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            final current = controller.text.trim();
                            final next = current.isEmpty
                                ? quickReason
                                : (current.contains(quickReason)
                                    ? current
                                    : '$current; $quickReason');
                            controller.value = TextEditingValue(
                              text: next,
                              selection:
                                  TextSelection.collapsed(offset: next.length),
                            );
                          },
                        ),
                    ],
                  ),
                ],
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    final accepted = await Navigator.of(context).push(route);
    await route.completed;
    final reason = controller.text;
    controller.dispose();
    if (accepted != true || !mounted) return;
    setState(() => busy = true);
    try {
      final res = await locator<HttpService>().putData(
        'api/user-verifications/${row['verification_id']}',
        {
          'verification_status': approved ? 'Approved' : 'Rejected',
          'rejection_reason': reason,
        },
      );
      final body = jsonDecode(res.body);
      if (body['success'] != true) {
        throw StateError(body['message'] ?? 'Review failed');
      }
      await load();
    } catch (e) {
      if (mounted) {
        locator<IDialogService>().showCustomPetDialog(e.toString());
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _showImageDialog(String imageUrl, String title) {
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
                    Icons.badge_outlined,
                    color: AdminTheme.amberAccent,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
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
    final filtered = _filteredRows;

    return Scaffold(
      backgroundColor: AdminTheme.bgCream,
      body: Column(
        children: [
          AdminHeader(
            title: 'Identity Verification',
            onBack: () => Navigator.of(context).pop(),
            onRefresh: busy ? null : load,
          ),
          AdminSearchBar(
            controller: _searchController,
            onChanged: (val) =>
                setState(() => _searchQuery = val.trim().toLowerCase()),
            onClear: () => setState(() => _searchQuery = ''),
            hintText: 'Search by name, CNIC, or address...',
          ),
          AdminFilterChips(
            options: _filters,
            selected: _selectedFilter,
            onSelected: (filter) => setState(() => _selectedFilter = filter),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: loading
                ? const Center(
                    child: CupertinoActivityIndicator(
                      radius: 16,
                      color: AdminTheme.espressoDark,
                    ),
                  )
                : error != null
                    ? _buildErrorView()
                    : filtered.isEmpty
                        ? _buildEmptyView()
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) =>
                                _buildVerificationCard(filtered[index]),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerificationCard(Map<String, dynamic> row) {
    final userName = (row['user_name'] ?? 'Unknown User').toString();
    final userRole = (row['user_role'] ?? 'User').toString();
    final cnicNumber =
        (row['cnic_number'] ?? '').toString().trim().isNotEmpty
            ? row['cnic_number'].toString()
            : 'Not provided';
    final address = (row['address'] ?? '').toString().trim().isNotEmpty
        ? row['address'].toString()
        : 'Not provided';
    final status = (row['verification_status'] ?? 'Pending').toString();

    final docs = <MapEntry<String, String?>>[
      MapEntry('CNIC Front', row['cnic_pic']?.toString()),
      MapEntry('CNIC Back', row['cnic_back_pic']?.toString()),
      MapEntry('Residence Proof', row['proof_of_residence']?.toString()),
    ];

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
                  Icons.person_outline_rounded,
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
                      userName,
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
                      userRole,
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
          _buildMetaRow('CNIC', cnicNumber),
          const SizedBox(height: 4),
          _buildMetaRow('Address', address, maxLines: 2),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: docs
                .map(
                  (entry) => _buildDocThumbnail(
                    label: entry.key,
                    imageUrl: entry.value,
                    userName: userName,
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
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
                    onPressed: busy ? null : () => review(row, false),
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
              const SizedBox(width: 10),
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
                    onPressed: busy ? null : () => review(row, true),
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

  Widget _buildMetaRow(String label, String value, {int maxLines = 1}) {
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
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildDocThumbnail({
    required String label,
    required String? imageUrl,
    required String userName,
  }) {
    final hasUrl = imageUrl != null && imageUrl.trim().isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap:
              hasUrl ? () => _showImageDialog(imageUrl, '$label — $userName') : null,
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
            Icons.verified_user_outlined,
            size: 48,
            color: AdminTheme.textMuted.withValues(alpha: 0.45),
          ),
          const SizedBox(height: 12),
          Text(
            _selectedFilter == 'All' && _searchQuery.isEmpty
                ? 'No identity submissions yet.'
                : 'No matching identity submissions found.',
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
              error ?? 'An error occurred',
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
              onPressed: load,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
