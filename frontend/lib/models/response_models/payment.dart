class Payment {
  final String? paymentId;
  final int? amount;
  final String? userId;
  final String? meetupId;

  Payment({
    this.paymentId,
    this.amount,
    this.userId,
    this.meetupId,
  });

  factory Payment.fromJson(Map<String, dynamic> json) {
    return Payment(
      paymentId: json['payment_id']?.toString(),
      amount: num.tryParse(json['amount'].toString())?.toInt(),
      userId: json['user_id']?.toString(),
      meetupId: json['meetup_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {};
    if (paymentId != null) data['payment_id'] = paymentId;
    if (amount != null) data['amount'] = amount;
    if (userId != null) data['user_id'] = userId;
    if (meetupId != null) data['meetup_id'] = meetupId;

    return data;
  }
}
