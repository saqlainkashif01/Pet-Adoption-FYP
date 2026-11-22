import 'package:flutter/material.dart';
import '../../models/hive_models/user.dart';
import '../../models/response_models/meetup.dart';
import '../transfer_payments.dart';

class PaymentModal extends StatelessWidget {
  final Meetup meetup;
  final User user;
  const PaymentModal({
    super.key,
    required this.meetup,
    required this.user,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: TransferPaymentsPage(meetup: meetup),
    );
  }
}
