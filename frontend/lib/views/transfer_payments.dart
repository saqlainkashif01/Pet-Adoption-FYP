import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../custom_widgets/app_network_image.dart';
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
  List<dynamic> rows = [];
  bool loading = true, busy = false, selecting = false;
  Timer? refreshTimer;
  int dialogs = 0;
  String? error;
  String get role =>
      locator<GlobalService>().activeRole.toLowerCase();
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
    super.dispose();
  }

  Future<void> load({bool quiet = false}) async {
    setState(() {
      if (!quiet) loading = true;
      error = null;
    });
    try {
      final data = await TransferPaymentService.list(null);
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
              builder: (context, setDialog) => AlertDialog(
                      title: const Text('Request an adoption payment'),
                      content: SizedBox(
                          width: 460,
                          child: SingleChildScrollView(
                              child: Form(
                                  key: key,
                                  child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        DropdownButtonFormField<String>(
                                            initialValue: recipient,
                                            isExpanded: true,
                                            decoration: const InputDecoration(
                                                labelText:
                                                    'Adopter who messaged you'),
                                            items: recipients
                                                .map((r) => DropdownMenuItem<
                                                        String>(
                                                    value:
                                                        r['user_id'].toString(),
                                                    child: Text(
                                                        '${r['name']} (#${r['user_id']})',
                                                        overflow: TextOverflow
                                                            .ellipsis)))
                                                .toList(),
                                            onChanged: (value) => setDialog(
                                                () => recipient = value),
                                            validator: (value) => value == null
                                                ? 'Select the adopter receiving this request'
                                                : null),
                                        const Text(
                                            'Enter the recipient account you own. The adopter transfers money using their bank or wallet, then submits evidence for admin review.'),
                                        TextFormField(
                                            controller: amount,
                                            decoration: const InputDecoration(
                                                labelText: 'Amount (PKR)'),
                                            keyboardType: TextInputType.number,
                                            validator: (v) {
                                              final n = int.tryParse(v ?? '');
                                              return n == null ||
                                                      n < 1 ||
                                                      n > 1000000
                                                  ? 'Enter a whole amount from 1 to 1,000,000'
                                                  : null;
                                            }),
                                        DropdownButtonFormField<String>(
                                            initialValue: method,
                                            decoration: const InputDecoration(
                                                labelText: 'Transfer method'),
                                            items: const [
                                              DropdownMenuItem(
                                                  value: 'bank',
                                                  child: Text('Bank transfer')),
                                              DropdownMenuItem(
                                                  value: 'jazzcash',
                                                  child: Text('JazzCash')),
                                              DropdownMenuItem(
                                                  value: 'easypaisa',
                                                  child: Text('Easypaisa'))
                                            ],
                                            onChanged: (v) =>
                                                setDialog(() => method = v!)),
                                        TextFormField(
                                            controller: title,
                                            maxLength: 100,
                                            decoration: const InputDecoration(
                                                labelText:
                                                    'Recipient account title'),
                                            validator: (v) => v
                                                        ?.trim()
                                                        .isNotEmpty ==
                                                    true
                                                ? null
                                                : 'Enter the account title'),
                                        TextFormField(
                                            controller: number,
                                            maxLength: 80,
                                            decoration: const InputDecoration(
                                                labelText:
                                                    'Account / IBAN / wallet number'),
                                            validator: (v) => v
                                                        ?.trim()
                                                        .isNotEmpty ==
                                                    true
                                                ? null
                                                : 'Enter the recipient account'),
                                        TextFormField(
                                            controller: bank,
                                            maxLength: 100,
                                            decoration: const InputDecoration(
                                                labelText:
                                                    'Bank or wallet provider name'),
                                            validator: (v) => v
                                                        ?.trim()
                                                        .isNotEmpty ==
                                                    true
                                                ? null
                                                : 'Enter the provider name'),
                                        TextFormField(
                                            controller: note,
                                            maxLength: 500,
                                            decoration: const InputDecoration(
                                                labelText:
                                                    'Payment purpose / instructions')),
                                      ])))),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel')),
                        FilledButton(
                            onPressed: () {
                              if (key.currentState!.validate()) {
                                Navigator.pop(context, true);
                              }
                            },
                            child: const Text('Send payment request'))
                      ])));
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
                'Request sent successfully to ${recipients.firstWhere((r) => r["user_id"].toString() == recipient)["name"]}.');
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
    try {
      final confirm = await dialog<bool>(
          builder: (context) => AlertDialog(
                  title: const Text('Submit transfer evidence'),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text(
                        'Transfer the requested amount to the displayed recipient using your bank/wallet first. This app does not charge your account. Upload a genuine receipt photo.'),
                    TextField(
                        controller: reference,
                        maxLength: 100,
                        decoration: const InputDecoration(
                            labelText: 'Bank / wallet transaction reference'))
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Choose receipt photo'))
                  ]));
      if (confirm != true || !mounted) return;
      if (reference.text.trim().length < 5) {
        _showMessage(
            'Enter the transaction reference shown on your receipt.');
        return;
      }
      final image = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (image != null && mounted) {
        await run(
            () => TransferPaymentService.receipt(row['request_id'].toString(),
                image.path, reference.text.trim()),
            success:
                'Payment receipt sent successfully. Awaiting admin verification.');
      }
    } finally {
      reference.dispose();
    }
  }

  Future<void> review(Map<String, dynamic> row, bool approve) async {
    final reason = TextEditingController();
    var checked = false;
    try {
      final confirm = await dialog<bool>(
          builder: (context) => StatefulBuilder(
              builder: (context, setDialog) => AlertDialog(
                      title: Text(approve
                          ? 'Verify receipt of funds'
                          : 'Reject payment evidence'),
                      content: approve
                          ? CheckboxListTile(
                              value: checked,
                              onChanged: (v) =>
                                  setDialog(() => checked = v == true),
                              title: const Text(
                                  'I checked the recipient bank/wallet statement and confirmed the amount, recipient and transaction reference. A receipt image alone is not proof of settlement.'))
                          : TextField(
                              controller: reason,
                              maxLength: 500,
                              decoration: const InputDecoration(
                                  labelText: 'Reason for rejection')),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel')),
                        FilledButton(
                            onPressed: approve && !checked
                                ? null
                                : () => Navigator.pop(context, true),
                            child: Text(approve ? 'Verify payment' : 'Reject'))
                      ])));
      if (confirm == true) {
        await run(() => TransferPaymentService.review(
            row['request_id'].toString(), approve ? 'Verified' : 'Rejected',
            reason: reason.text.trim()));
      }
    } finally {
      reason.dispose();
    }
  }

  Widget card(Map<String, dynamic> row) => Card(
      child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                '${row['pet_name'] ?? "Adoption payment"} — PKR ${row['amount']}',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            Text(
                role == 'adopter'
                    ? 'From: ${row['donor_name']}'
                    : role == 'donor'
                        ? 'To: ${row['adopter_name']}'
                        : 'Donor: ${row['donor_name']} • Adopter: ${row['adopter_name']}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('Status: ${row['status']}'),
            Text(
                'Donor: ${row['donor_name']} • Adopter: ${row['adopter_name']}'),
            SelectableText(
                'Method: ${row['method']}\nRecipient: ${row['account_title']}\nProvider: ${row['bank_name']}\nAccount: ${row['account_number']}'),
            if ((row['instructions'] ?? '').toString().isNotEmpty)
              Text(row['instructions'].toString()),
            if (row['transaction_reference'] != null)
              SelectableText(
                  'Transaction reference: ${row['transaction_reference']}'),
            if (row['rejection_reason'] != null)
              Text('Rejected: ${row['rejection_reason']}',
                  style: const TextStyle(color: Colors.red)),
            if (row['receipt_url'] != null)
              InkWell(
                  onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => Dialog(
                          child: InteractiveViewer(
                              child: AppNetworkImage(
                                  imageUrl: row['receipt_url'],
                                  fit: BoxFit.contain)))),
                  child: AppNetworkImage(
                      imageUrl: row['receipt_url'],
                      height: 180,
                      fit: BoxFit.contain)),
            if (role == 'adopter' &&
                ['Requested', 'Rejected'].contains(row['status']))
              FilledButton.icon(
                  onPressed: busy ? null : () => submit(row),
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Submit payment receipt')),
            if (role == 'admin' && row['status'] == 'Submitted')
              Wrap(spacing: 12, children: [
                FilledButton(
                    onPressed: busy ? null : () => review(row, true),
                    child: const Text('Verify funds received')),
                OutlinedButton(
                    onPressed: busy ? null : () => review(row, false),
                    child: const Text('Reject evidence'))
              ]),
            if (row['status'] == 'Submitted')
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Evidence submitted. Payment stays unverified until an administrator checks it.',
                  style: TextStyle(color: Colors.orange, fontWeight: FontWeight.w500),
                ),
              ),
            if (row['status'] == 'Verified')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green.shade700, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Payment verified by administrator.',
                      style: TextStyle(
                        color: Colors.green.shade700,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
          ])));
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Payment requests'), actions: [
        IconButton(
            onPressed: busy ? null : () => load(),
            tooltip: 'Refresh payments',
            icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: () => load(),
                  child: ListView(
                      padding: const EdgeInsets.all(16),
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        const Text(
                            'Bank / wallet transfer with manual admin verification. Use the exact request details. Never share your bank password, PIN or OTP.'),
                        if (busy) const LinearProgressIndicator(),
                        if (error != null)
                          Text(error!, style: const TextStyle(color: Colors.red)),
                        if (rows.isEmpty && error == null)
                          const Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                  'No payment requests yet. Requests addressed to your account will appear here automatically.')),
                        if (role == 'donor' && error == null)
                          FilledButton.icon(
                              onPressed: busy || selecting ? null : request,
                              icon: const Icon(Icons.request_quote),
                              label: const Text('Send payment request')),
                        for (final row in rows)
                          card(Map<String, dynamic>.from(row as Map)),
                      ]),
                )));
}
