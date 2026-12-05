import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../custom_widgets/admin_ui.dart';
import '../custom_widgets/app_network_image.dart';
import '../custom_widgets/pet_match_loader.dart';
import '../helpers/locator.dart';
import '../models/response_models/meetup.dart';
import '../services/global_service.dart';
import '../services/transfer_payment_service.dart';
import '../services/dialog_service.dart';

class TransferPaymentsPage extends StatefulWidget {
  final Meetup? meetup;
  const TransferPaymentsPage({super.key, this.meetup});
  @override
  State<TransferPaymentsPage> createState() => _TransferPaymentsPageState();
}

class _TransferPaymentsPageState extends State<TransferPaymentsPage> {
  // Production-grade FYP Theme Palette
  static const Color espresso = Color(0xFF411801);
  static const Color amber = Color(0xFFFF9B04);
  static const Color cream = Color(0xFFFFF7ED);
  static const Color cardBorderColor = Color(0xFFEFE9E1);
  static const Color textMuted = Color(0xFF7D6B5D);

  static const Color statusGreen = Color(0xFF15803D);
  static const Color statusGreenBg = Color(0xFFF0FDF4);
  static const Color statusGreenBorder = Color(0xFF86EFAC);

  static const Color statusAmber = Color(0xFFB45309);
  static const Color statusAmberBg = Color(0xFFFFF7ED);
  static const Color statusAmberBorder = Color(0xFFFBBF24);

  static const Color statusRed = Color(0xFFB91C1C);
  static const Color statusRedBg = Color(0xFFFEF2F2);
  static const Color statusRedBorder = Color(0xFFFCA5A5);

  List<dynamic> rows = [];
  bool loading = true, busy = false, selecting = false;
  Timer? refreshTimer;
  int dialogs = 0;
  String? error;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'All';

  String get role => locator<GlobalService>().activeRole.toLowerCase();

  List<dynamic> get _filteredRows {
    if (role != 'admin') return rows;
    return rows.where((item) {
      final row = Map<String, dynamic>.from(item as Map);
      final status = (row['status'] ?? 'Requested').toString().toLowerCase();
      if (_statusFilter == 'Pending' &&
          !['requested', 'submitted', 'pending'].contains(status)) {
        return false;
      }
      if (_statusFilter == 'Approved' &&
          !['verified', 'approved', 'paid'].contains(status)) {
        return false;
      }
      if (_statusFilter == 'Rejected' && status != 'rejected') {
        return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        final petName = (row['pet_name'] ?? '').toString().toLowerCase();
        final reqId = (row['request_id'] ?? '').toString().toLowerCase();
        final adopter = (row['adopter_email'] ?? row['adopter_name'] ?? '')
            .toString()
            .toLowerCase();
        final donor = (row['donor_email'] ?? row['donor_name'] ?? '')
            .toString()
            .toLowerCase();
        if (!petName.contains(q) &&
            !reqId.contains(q) &&
            !adopter.contains(q) &&
            !donor.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  Future<T?> dialog<T>({required WidgetBuilder builder}) async {
    dialogs++;
    final route = DialogRoute<T>(context: context, builder: builder);
    final result =
        await Navigator.of(context, rootNavigator: true).push<T>(route);
    // Controllers remain alive until the closing dialog leaves the overlay.
    await route.completed;
    dialogs--;
    return result;
  }

  @override
  void initState() {
    super.initState();
    load();
    refreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !busy && !loading && !selecting && dialogs == 0) {
        load(quiet: true);
      }
    });
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> load({bool quiet = false}) async {
    setState(() {
      if (!quiet) loading = true;
      error = null;
    });
    try {
      final data = await TransferPaymentService.list(widget.meetup?.meetupId);
      if (mounted) setState(() => rows = data);
    } catch (e) {
      if (mounted) {
        setState(() => error = e.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _showMessage(String message) {
    if (locator.isRegistered<IDialogService>()) {
      locator<IDialogService>().showCustomPetDialog(message);
    }
  }

  Future<void> run(Future<void> Function() action,
      {String success = 'Payment request updated.'}) async {
    if (busy || !mounted) return;
    setState(() => busy = true);
    try {
      await action();
      if (mounted) {
        _showMessage(success);
        await load();
      }
    } catch (e) {
      if (mounted) {
        _showMessage(e.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  InputDecoration _pillInputDecoration({
    required String labelText,
    String? hintText,
    IconData? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixIcon: prefixIcon != null
          ? Icon(prefixIcon, color: espresso, size: 20)
          : null,
      suffixIcon: suffixIcon,
      labelStyle: TextStyle(
          color: Colors.grey.shade700,
          fontSize: 13,
          fontWeight: FontWeight.w500),
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Color(0xFFE0D8D0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Color(0xFFE0D8D0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: espresso, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Color(0xFFDC2626)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.8),
      ),
    );
  }

  Widget _buildPrimaryButton({
    required String text,
    required VoidCallback? onPressed,
    IconData? icon,
    bool isLoading = false,
  }) {
    final isAdmin = role == 'admin';
    return SizedBox(
      width: double.infinity,
      height: isAdmin ? 38 : 48,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: AdminTheme.espressoDark,
          foregroundColor: Colors.white,
          disabledBackgroundColor: espresso.withOpacity(0.45),
          disabledForegroundColor: Colors.white70,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(isAdmin ? 10 : 30),
          ),
        ),
        onPressed: isLoading ? null : onPressed,
        child: isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CupertinoActivityIndicator(
                  radius: 10,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildSecondaryButton({
    required String text,
    required VoidCallback? onPressed,
    IconData? icon,
    Color? color,
  }) {
    final btnColor = color ?? AdminTheme.espressoDark;
    final isAdmin = role == 'admin';
    return SizedBox(
      width: double.infinity,
      height: isAdmin ? 38 : 48,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: btnColor,
          side: BorderSide(
            color: color != null
                ? color.withOpacity(0.4)
                : const Color(0xFFD1C7BD),
            width: 1.4,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(isAdmin ? 10 : 30),
          ),
        ),
        onPressed: onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18),
              const SizedBox(width: 8),
            ],
            Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String? status) {
    final s = (status ?? 'Requested').toLowerCase();
    Color bg;
    Color fg;
    IconData icon;
    String label;

    if (s == 'verified' || s == 'approved' || s == 'paid') {
      bg = statusGreenBg;
      fg = statusGreen;
      icon = Icons.check_circle_rounded;
      label = 'Verified';
    } else if (s == 'rejected') {
      bg = statusRedBg;
      fg = statusRed;
      icon = Icons.cancel_rounded;
      label = 'Rejected';
    } else if (s == 'submitted') {
      bg = statusAmberBg;
      fg = statusAmber;
      icon = Icons.hourglass_top_rounded;
      label = 'Under Review';
    } else {
      bg = statusAmberBg;
      fg = statusAmber;
      icon = Icons.schedule_rounded;
      label = 'Pending';
    }

    return AdminStatusBadge(
      label: label,
      foregroundColor: fg,
      backgroundColor: bg,
      icon: icon,
    );
  }

  IconData _methodIcon(dynamic method) {
    final m = method?.toString().toLowerCase() ?? '';
    if (m == 'bank') return Icons.account_balance_rounded;
    if (m == 'jazzcash') return Icons.phone_android_rounded;
    if (m == 'easypaisa') return Icons.account_balance_wallet_rounded;
    return Icons.payment_rounded;
  }

  String _methodLabel(dynamic method) {
    final m = method?.toString().toLowerCase() ?? '';
    if (m == 'bank') return 'Bank Transfer';
    if (m == 'jazzcash') return 'JazzCash';
    if (m == 'easypaisa') return 'Easypaisa';
    if (m.isNotEmpty) {
      return '${m[0].toUpperCase()}${m.substring(1)}';
    }
    return 'Transfer';
  }

  void _showFullReceipt(String url, {String? reference}) {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Payment Receipt Slip',
                        style: TextStyle(
                          color: espresso,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (reference != null && reference.isNotEmpty)
                        Text(
                          'Ref: $reference',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: espresso),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  color: const Color(0xFFF3F4F6),
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.6,
                  ),
                  child: InteractiveViewer(
                    maxScale: 4.0,
                    child: AppNetworkImage(
                      imageUrl: url,
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Pinch or drag to zoom and inspect transaction reference.',
                textAlign: TextAlign.center,
                style: TextStyle(color: textMuted, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> request() async {
    if (selecting || busy) return;
    setState(() => selecting = true);
    final amount = TextEditingController(),
        title = TextEditingController(),
        number = TextEditingController(),
        bank = TextEditingController(),
        note = TextEditingController();
    final key = GlobalKey<FormState>();
    var method = 'bank';
    String? recipient;
    try {
      final recipients = await TransferPaymentService.recipients();
      if (!mounted) return;
      if (recipients.isEmpty) {
        _showMessage(
            'No adopters have messaged you yet. Ask the adopter to send you a message first.');
        return;
      }
      if (recipients
          .any((r) => r['user_id'].toString() == widget.meetup?.adopterId)) {
        recipient = widget.meetup?.adopterId;
      }
      final accepted = await dialog<bool>(
        builder: (context) => StatefulBuilder(
          builder: (context, setDialog) => Dialog(
            backgroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: key,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'Request an Adoption Payment',
                              style: TextStyle(
                                color: espresso,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded,
                                color: espresso, size: 20),
                            onPressed: () => Navigator.pop(context, false),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cream,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: amber.withOpacity(0.3)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.info_outline_rounded,
                                color: espresso, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Enter your genuine receiving account. The adopter transfers funds via bank or mobile wallet, then submits slip evidence for admin verification.',
                                style: TextStyle(
                                  color: Colors.grey.shade800,
                                  fontSize: 12,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: recipient,
                        isExpanded: true,
                        decoration: _pillInputDecoration(
                          labelText: 'Adopter who messaged you',
                          prefixIcon: Icons.person_outline_rounded,
                        ),
                        items: recipients
                            .map((r) => DropdownMenuItem<String>(
                                  value: r['user_id'].toString(),
                                  child: Text(
                                    '${r['name']} (#${r['user_id']})',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ))
                            .toList(),
                        onChanged: (value) =>
                            setDialog(() => recipient = value),
                        validator: (value) => value == null
                            ? 'Select the adopter receiving this request'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: amount,
                        decoration: _pillInputDecoration(
                          labelText: 'Fee Amount (PKR)',
                          hintText: 'e.g. 5000',
                          prefixIcon: Icons.payments_outlined,
                        ),
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          final n = int.tryParse(v ?? '');
                          return n == null || n < 1 || n > 1000000
                              ? 'Enter a whole amount from 1 to 1,000,000'
                              : null;
                        },
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: method,
                        decoration: _pillInputDecoration(
                          labelText: 'Transfer method',
                          prefixIcon: _methodIcon(method),
                        ),
                        items: const [
                          DropdownMenuItem(
                              value: 'bank',
                              child: Text('Bank transfer (IBAN/Account)')),
                          DropdownMenuItem(
                              value: 'jazzcash', child: Text('JazzCash Wallet')),
                          DropdownMenuItem(
                              value: 'easypaisa',
                              child: Text('Easypaisa Wallet')),
                        ],
                        onChanged: (v) => setDialog(() => method = v!),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: title,
                        maxLength: 100,
                        decoration: _pillInputDecoration(
                          labelText: 'Recipient Account Title',
                          hintText: 'Full name on account',
                          prefixIcon: Icons.badge_outlined,
                        ),
                        validator: (v) => v?.trim().isNotEmpty == true
                            ? null
                            : 'Enter the account title',
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: number,
                        maxLength: 80,
                        decoration: _pillInputDecoration(
                          labelText: 'Account / IBAN / Wallet Number',
                          hintText: 'e.g. PK00BANK... or 03001234567',
                          prefixIcon: Icons.numbers_rounded,
                        ),
                        validator: (v) => v?.trim().isNotEmpty == true
                            ? null
                            : 'Enter the recipient account number',
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: bank,
                        maxLength: 100,
                        decoration: _pillInputDecoration(
                          labelText: 'Bank or Wallet Provider Name',
                          hintText: 'e.g. Meezan Bank, HBL, JazzCash',
                          prefixIcon: Icons.account_balance_outlined,
                        ),
                        validator: (v) => v?.trim().isNotEmpty == true
                            ? null
                            : 'Enter the provider name',
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: note,
                        maxLength: 500,
                        maxLines: 2,
                        decoration: _pillInputDecoration(
                          labelText: 'Payment Purpose / Instructions',
                          hintText: 'Optional instructions for the adopter',
                          prefixIcon: Icons.notes_rounded,
                        ),
                      ),
                      const SizedBox(height: 20),
                      _buildPrimaryButton(
                        text: 'Send Payment Request',
                        icon: Icons.send_rounded,
                        onPressed: () {
                          if (key.currentState!.validate()) {
                            Navigator.pop(context, true);
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      _buildSecondaryButton(
                        text: 'Cancel',
                        onPressed: () => Navigator.pop(context, false),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      if (accepted == true) {
        await run(
          () => TransferPaymentService.create({
            'meetup_id': recipient == widget.meetup?.adopterId
                ? widget.meetup?.meetupId
                : null,
            'adopter_id': recipient,
            'amount': int.parse(amount.text),
            'method': method,
            'account_title': title.text.trim(),
            'account_number': number.text.trim(),
            'bank_name': bank.text.trim(),
            'instructions': note.text.trim()
          }),
          success:
              'Request sent successfully to ${recipients.firstWhere((r) => r["user_id"].toString() == recipient)["name"]}.',
        );
      }
    } catch (e) {
      if (mounted) {
        _showMessage(e.toString().replaceFirst('Bad state: ', ''));
      }
    } finally {
      if (mounted) setState(() => selecting = false);
      amount.dispose();
      title.dispose();
      number.dispose();
      bank.dispose();
      note.dispose();
    }
  }

  Future<void> submit(Map<String, dynamic> row) async {
    final reference = TextEditingController(
        text: row['transaction_reference']?.toString() ?? '');
    XFile? pickedImage;
    Uint8List? pickedBytes;
    final formKey = GlobalKey<FormState>();

    try {
      final confirm = await dialog<bool>(
        builder: (context) => StatefulBuilder(
          builder: (context, setDialog) => Dialog(
            backgroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'Submit Payment Evidence',
                              style: TextStyle(
                                color: espresso,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded,
                                color: espresso, size: 20),
                            onPressed: () => Navigator.pop(context, false),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Instruction card
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cream,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: amber.withOpacity(0.3)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.info_outline_rounded,
                                color: espresso, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Transfer the exact fee of PKR ${row['amount']} to the recipient details below first. This app records manual transfers; upload a genuine receipt slip/screenshot.',
                                style: TextStyle(
                                  color: Colors.grey.shade800,
                                  fontSize: 12,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Recipient Summary Box
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAFAF9),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE7E5E4)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(_methodIcon(row['method']),
                                    size: 16, color: espresso),
                                const SizedBox(width: 6),
                                Text(
                                  _methodLabel(row['method']),
                                  style: const TextStyle(
                                    color: espresso,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            _detailRow('Recipient', row['account_title'] ?? 'N/A'),
                            _detailRow('Provider', row['bank_name'] ?? 'N/A'),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: _detailRow('Account #',
                                      row['account_number'] ?? 'N/A'),
                                ),
                                if (row['account_number'] != null)
                                  InkWell(
                                    onTap: () {
                                      Clipboard.setData(ClipboardData(
                                          text: row['account_number'].toString()));
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              'Account number copied to clipboard'),
                                          duration: Duration(seconds: 2),
                                        ),
                                      );
                                    },
                                    borderRadius: BorderRadius.circular(8),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: const [
                                          Icon(Icons.copy_rounded,
                                              size: 14, color: amber),
                                          SizedBox(width: 3),
                                          Text('Copy',
                                              style: TextStyle(
                                                  color: amber,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Reference ID Pill Input
                      TextFormField(
                        controller: reference,
                        maxLength: 100,
                        decoration: _pillInputDecoration(
                          labelText: 'Bank / Wallet Transaction Reference',
                          hintText: 'e.g. TID123456789 or Bank Ref',
                          prefixIcon: Icons.tag_rounded,
                        ),
                        validator: (v) {
                          if (v == null || v.trim().length < 5) {
                            return 'Enter the transaction reference from your slip (min 5 chars)';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      // Receipt upload zone: rounded dashed/tinted card
                      InkWell(
                        onTap: () async {
                          final image = await ImagePicker()
                              .pickImage(source: ImageSource.gallery);
                          if (image != null) {
                            final bytes = await image.readAsBytes();
                            setDialog(() {
                              pickedImage = image;
                              pickedBytes = bytes;
                            });
                          }
                        },
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              vertical: 18, horizontal: 16),
                          decoration: BoxDecoration(
                            color: cream,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: amber.withOpacity(0.55),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            children: [
                              if (pickedBytes != null) ...[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.memory(
                                    pickedBytes!,
                                    height: 120,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.check_circle_rounded,
                                        size: 16, color: statusGreen),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        pickedImage?.name ?? 'Receipt attached',
                                        style: const TextStyle(
                                          color: espresso,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Tap to choose a different image',
                                  style: TextStyle(
                                      color: textMuted, fontSize: 11),
                                ),
                              ] else ...[
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: amber.withOpacity(0.3)),
                                  ),
                                  child: const Icon(
                                    Icons.cloud_upload_outlined,
                                    color: espresso,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'Upload Payment Slip / Screenshot',
                                  style: TextStyle(
                                    color: espresso,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Tap to select genuine receipt from gallery',
                                  style: TextStyle(
                                      color: textMuted, fontSize: 12),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      _buildPrimaryButton(
                        text: 'Submit Payment',
                        icon: Icons.check_circle_outline_rounded,
                        onPressed: () {
                          if (formKey.currentState!.validate()) {
                            if (pickedImage == null) {
                              _showMessage('Please select a receipt photo to upload.');
                              return;
                            }
                            Navigator.pop(context, true);
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      _buildSecondaryButton(
                        text: 'Cancel',
                        onPressed: () => Navigator.pop(context, false),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      if (confirm == true && pickedImage != null && mounted) {
        await run(
          () => TransferPaymentService.receipt(
            row['request_id'].toString(),
            pickedImage!.path,
            reference.text.trim(),
          ),
          success:
              'Payment receipt sent successfully. Awaiting admin verification.',
        );
      }
    } finally {
      reference.dispose();
    }
  }

  Future<void> review(Map<String, dynamic> row, bool approve) async {
    final reason = TextEditingController();
    var checked = false;
    final formKey = GlobalKey<FormState>();

    try {
      final confirm = await dialog<bool>(
        builder: (context) => StatefulBuilder(
          builder: (context, setDialog) => Dialog(
            backgroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              approve
                                  ? 'Verify Receipt of Funds'
                                  : 'Reject Payment Evidence',
                              style: TextStyle(
                                color: approve ? espresso : statusRed,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded,
                                color: espresso, size: 20),
                            onPressed: () => Navigator.pop(context, false),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (approve) ...[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cream,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: amber.withOpacity(0.35)),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Checkbox(
                                activeColor: espresso,
                                value: checked,
                                onChanged: (v) =>
                                    setDialog(() => checked = v == true),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'I checked the recipient bank/wallet statement and confirmed the amount (PKR ${row['amount']}), recipient title, and transaction reference. A receipt image alone is not proof of settlement.',
                                  style: TextStyle(
                                    color: Colors.grey.shade900,
                                    fontSize: 13,
                                    height: 1.4,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: statusRedBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: statusRedBorder),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.warning_amber_rounded,
                                  color: statusRed, size: 18),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Provide a concise, constructive reason for rejecting this evidence so the adopter can correct it.',
                                  style: TextStyle(
                                    color: statusRed,
                                    fontSize: 12,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: reason,
                          maxLength: 500,
                          maxLines: 3,
                          decoration: _pillInputDecoration(
                            labelText: 'Reason for rejection',
                            hintText:
                                'e.g. Funds not reflected in statement / Invalid reference',
                            prefixIcon: Icons.edit_note_rounded,
                          ),
                          validator: (v) => v?.trim().isNotEmpty == true
                              ? null
                              : 'Enter the rejection reason',
                        ),
                      ],
                      const SizedBox(height: 22),
                      _buildPrimaryButton(
                        text: approve ? 'Approve Payment' : 'Reject Payment',
                        icon: approve
                            ? Icons.verified_user_rounded
                            : Icons.cancel_outlined,
                        onPressed: approve && !checked
                            ? null
                            : () {
                                if (approve) {
                                  Navigator.pop(context, true);
                                } else {
                                  if (formKey.currentState!.validate()) {
                                    Navigator.pop(context, true);
                                  }
                                }
                              },
                      ),
                      const SizedBox(height: 10),
                      _buildSecondaryButton(
                        text: 'Cancel',
                        onPressed: () => Navigator.pop(context, false),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      if (confirm == true) {
        await run(() => TransferPaymentService.review(
            row['request_id'].toString(), approve ? 'Verified' : 'Rejected',
            reason: reason.text.trim()));
      }
    } finally {
      reason.dispose();
    }
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 85,
            child: Text(
              '$label:',
              style: const TextStyle(
                color: textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: espresso,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentCard(Map<String, dynamic> row) {
    final petName = (row['pet_name'] ?? '').toString().trim();
    final status = (row['status'] ?? 'Requested').toString();
    final amount = row['amount'] ?? 0;
    final method = row['method'];
    final receiptUrl = row['receipt_url'];

    return AdminCard(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header Row: Pet thumbnail avatar on left, status badge on right
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: cream,
                  shape: BoxShape.circle,
                  border: Border.all(color: amber.withOpacity(0.28), width: 1.5),
                ),
                child: const Icon(Icons.pets_rounded, color: espresso, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      petName.isNotEmpty ? petName : 'Adoption Payment',
                      style: const TextStyle(
                        color: espresso,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Request #${row['request_id'] ?? ''}',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              _buildStatusBadge(status),
            ],
          ),
          const SizedBox(height: 14),

          // 2. Amount & Transfer Method Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: cream.withOpacity(0.65),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: amber.withOpacity(0.22)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Adoption / Care Fee',
                      style: TextStyle(
                        color: textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'PKR $amount',
                      style: const TextStyle(
                        color: espresso,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_methodIcon(method), size: 14, color: espresso),
                      const SizedBox(width: 5),
                      Text(
                        _methodLabel(method),
                        style: const TextStyle(
                          color: espresso,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 3. Metadata Rows: Donor / Adopter details
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFAF9),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE7E5E4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.people_outline_rounded,
                        size: 15, color: espresso),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        role == 'adopter'
                            ? 'Recipient: ${row['donor_name']}'
                            : role == 'donor'
                                ? 'Payer: ${row['adopter_name']}'
                                : 'Recipient: ${row['donor_name']}  •  Payer: ${row['adopter_name']}',
                        style: const TextStyle(
                          color: espresso,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Divider(height: 1, color: Color(0xFFE7E5E4)),
                ),
                _detailRow('Account Title', row['account_title'] ?? 'N/A'),
                _detailRow('Provider', row['bank_name'] ?? 'N/A'),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: _detailRow(
                          'Account #', row['account_number'] ?? 'N/A'),
                    ),
                    if (row['account_number'] != null)
                      InkWell(
                        onTap: () {
                          Clipboard.setData(ClipboardData(
                              text: row['account_number'].toString()));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Account number copied'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(6),
                        child: const Padding(
                          padding:
                              EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          child: Icon(Icons.copy_rounded,
                              size: 14, color: amber),
                        ),
                      ),
                  ],
                ),
                if ((row['instructions'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  _detailRow('Note', row['instructions'].toString()),
                ],
                if (row['transaction_reference'] != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.tag_rounded, size: 14, color: amber),
                      const SizedBox(width: 4),
                      Text(
                        'Ref ID: ${row['transaction_reference']}',
                        style: const TextStyle(
                          color: espresso,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Rejection warning if present
          if (row['rejection_reason'] != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: statusRedBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: statusRedBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded,
                      color: statusRed, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Rejection reason: ${row['rejection_reason']}',
                      style: const TextStyle(
                        color: statusRed,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // 4. Receipt Preview: Rounded thumbnail expanding cleanly on tap
          if (receiptUrl != null) ...[
            const SizedBox(height: 14),
            InkWell(
              onTap: () => _showFullReceipt(
                receiptUrl,
                reference: row['transaction_reference']?.toString(),
              ),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 150,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AppNetworkImage(
                        imageUrl: receiptUrl,
                        width: double.infinity,
                        height: 150,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.68),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.zoom_in_rounded,
                                color: Colors.white, size: 14),
                            SizedBox(width: 4),
                            Text(
                              'View Slip',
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
                  ],
                ),
              ),
            ),
          ],

          // Status Information Banner
          if (status == 'Submitted') ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: statusAmberBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: statusAmberBorder),
              ),
              child: const Row(
                children: [
                  Icon(Icons.hourglass_bottom_rounded,
                      color: statusAmber, size: 16),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Evidence submitted. Payment stays under review until an administrator checks it.',
                      style: TextStyle(
                        color: statusAmber,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (status == 'Verified') ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: statusGreenBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: statusGreenBorder),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle_rounded,
                      color: statusGreen, size: 16),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Payment verified and confirmed by administrator.',
                      style: TextStyle(
                        color: statusGreen,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // 5. Action Buttons
          if (role == 'adopter' && ['Requested', 'Rejected'].contains(status)) ...[
            const SizedBox(height: 16),
            _buildPrimaryButton(
              text: status == 'Rejected'
                  ? 'Re-upload Payment Receipt'
                  : 'Submit Payment Receipt',
              icon: Icons.upload_file_rounded,
              onPressed: busy ? null : () => submit(row),
            ),
          ],

          if (role == 'admin' && status == 'Submitted') ...[
            const SizedBox(height: 16),
            _buildPrimaryButton(
              text: 'Approve Payment',
              icon: Icons.verified_user_rounded,
              onPressed: busy ? null : () => review(row, true),
            ),
            const SizedBox(height: 8),
            _buildSecondaryButton(
              text: 'Reject Evidence',
              icon: Icons.close_rounded,
              color: statusRed,
              onPressed: busy ? null : () => review(row, false),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cardBorderColor, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: cream,
                  shape: BoxShape.circle,
                  border: Border.all(color: amber.withOpacity(0.4), width: 2),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 38,
                  color: espresso,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'No Payment Requests Yet',
                style: TextStyle(
                  color: espresso,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'Payment requests, bank/wallet transfer details, and verified receipts will appear here automatically.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: textMuted,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              if (widget.meetup?.isFreeAdoption == true) ...[
                const SizedBox(height: 20),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: statusGreenBg,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: statusGreenBorder),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle, color: statusGreen, size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Free Adoption • No Payment Required',
                        style: TextStyle(
                          color: statusGreen,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (role == 'donor' && error == null) ...[
                const SizedBox(height: 24),
                _buildPrimaryButton(
                  text: 'Send Payment Request',
                  icon: Icons.add_card_rounded,
                  onPressed: busy || selecting ? null : request,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final displayedRows = _filteredRows;
    return Scaffold(
      backgroundColor: AdminTheme.bgCream,
      body: Column(
        children: [
          AdminHeader(
            title: widget.meetup != null ? 'Adoption Payment' : 'Payment Requests',
            onBack: () => Navigator.pop(context),
            onRefresh: busy ? null : () => load(),
          ),
          if (role == 'admin') ...[
            AdminSearchBar(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val),
              onClear: () => setState(() => _searchQuery = ''),
              hintText: 'Search by pet, request ID, or user...',
            ),
            AdminFilterChips(
              options: const ['All', 'Pending', 'Approved', 'Rejected'],
              selected: _statusFilter,
              onSelected: (val) => setState(() => _statusFilter = val),
            ),
          ],
          if (busy)
            const LinearProgressIndicator(
              backgroundColor: cream,
              valueColor: AlwaysStoppedAnimation<Color>(amber),
            ),
          Expanded(
            child: loading
                ? const Center(
                    child: PetMatchLoader(
                      message: 'Loading payment requests...',
                    ),
                  )
                : RefreshIndicator(
                    color: amber,
                    onRefresh: () => load(),
                    child: ListView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 16),
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                          // Guidance Banner
                          Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: cream,
                              borderRadius: BorderRadius.circular(14),
                              border:
                                  Border.all(color: amber.withOpacity(0.35)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.security_rounded,
                                    color: espresso, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Bank / wallet transfer with manual admin verification. Use the exact request details. Never share your bank password, PIN or OTP.',
                                    style: TextStyle(
                                      color: Colors.grey.shade800,
                                      fontSize: 12,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          if (error != null)
                            Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: statusRedBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: statusRedBorder),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline_rounded,
                                      color: statusRed, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      error!,
                                      style: const TextStyle(
                                        color: statusRed,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          if (widget.meetup?.isFreeAdoption == true &&
                              rows.isNotEmpty) ...[
                            Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: statusGreenBg,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: statusGreenBorder),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check_circle,
                                      color: statusGreen, size: 18),
                                  SizedBox(width: 8),
                                  Text(
                                    'Free Adoption • No Payment Required',
                                    style: TextStyle(
                                      color: statusGreen,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ] else if (role == 'donor' &&
                              rows.isNotEmpty &&
                              error == null) ...[
                            _buildPrimaryButton(
                              text: 'Send Payment Request',
                              icon: Icons.add_card_rounded,
                              onPressed: busy || selecting ? null : request,
                            ),
                            const SizedBox(height: 16),
                          ],

                          if (displayedRows.isEmpty && error == null)
                            _buildEmptyState()
                          else
                            for (final row in displayedRows)
                              _buildPaymentCard(
                                  Map<String, dynamic>.from(row as Map)),
                        ],
                      ),
                    ),
          ),
        ],
      ),
    );
  }
}
