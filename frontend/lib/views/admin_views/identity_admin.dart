import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../custom_widgets/app_network_image.dart';
import '../../helpers/locator.dart';
import '../../services/http_service.dart';
import '../../services/dialog_service.dart';

class IdentityAdminPage extends StatefulWidget {
  const IdentityAdminPage({super.key});
  @override
  State<IdentityAdminPage> createState() => _IdentityAdminPageState();
}

class _IdentityAdminPageState extends State<IdentityAdminPage> {
  List<dynamic> rows = [];
  bool loading = true, busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => loading = true);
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

  Future<void> review(Map<String, dynamic> row, bool approved) async {
    if (busy) return;
    final controller = TextEditingController();
    final route = DialogRoute<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text(approved
                    ? 'Approve this identity?'
                    : 'Reject this identity?'),
                content: approved
                    ? const Text(
                        'Check both CNIC sides and the submitted address before approving.')
                    : TextField(
                        controller: controller,
                        maxLength: 500,
                        decoration: const InputDecoration(
                            labelText: 'Rejection reason')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Confirm'))
                ]));
    final accepted = await Navigator.of(context).push(route);
    await route.completed;
    final reason = controller.text;
    controller.dispose();
    if (accepted != true || !mounted) return;
    setState(() => busy = true);
    try {
      final res = await locator<HttpService>()
          .putData('api/user-verifications/${row['verification_id']}', {
        'verification_status': approved ? 'Approved' : 'Rejected',
        'rejection_reason': reason
      });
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

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Identity verification'), actions: [
        IconButton(
            onPressed: busy ? null : load, icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: loading
              ? const Center(
                  child: CupertinoActivityIndicator(
                    radius: 16,
                    color: Color(0xFF3E2723),
                  ),
                )
              : ListView(padding: const EdgeInsets.all(16), children: [
                  if (error != null) Text(error!),
                  if (rows.isEmpty) const Text('No identity submissions yet.'),
                  for (final raw in rows)
                    Builder(builder: (context) {
                      final row = Map<String, dynamic>.from(raw as Map);
                      return Card(
                          child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                        '${row['user_name']} — ${row['user_role']}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 20)),
                                    Text(
                                        'CNIC: ${row['cnic_number'] ?? "Not provided"}'),
                                    Text(
                                        'Address: ${row['address'] ?? "Not provided"}'),
                                    Text(
                                        'Status: ${row['verification_status']}'),
                                    for (final entry in {
                                      'CNIC front': row['cnic_pic'],
                                      'CNIC back': row['cnic_back_pic'],
                                      'Residence proof':
                                          row['proof_of_residence']
                                    }.entries)
                                      if (entry.value != null)
                                        Column(children: [
                                          Text(entry.key),
                                          AppNetworkImage(
                                              imageUrl: entry.value,
                                              height: 190,
                                              fit: BoxFit.contain)
                                        ]),
                                    Wrap(spacing: 12, children: [
                                      FilledButton(
                                          onPressed: busy
                                              ? null
                                              : () => review(row, true),
                                          child:
                                              const Text('Approve identity')),
                                      OutlinedButton(
                                          onPressed: busy
                                              ? null
                                              : () => review(row, false),
                                          child: const Text('Reject identity'))
                                    ]),
                                  ])));
                    }),
                ])));
}
