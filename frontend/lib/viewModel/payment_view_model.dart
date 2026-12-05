import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:petadoption/helpers/constants.dart';
import 'package:petadoption/helpers/locator.dart';
import 'package:petadoption/models/error_models/error_reponse.dart';
import 'package:petadoption/models/response_models/payment.dart';
import 'package:petadoption/services/api_service.dart';
import 'package:petadoption/services/global_service.dart';
import 'package:petadoption/viewModel/admin_view_models/secureMeetup_admin_view_model.dart';
import 'package:petadoption/viewModel/base_view_model.dart';
import '../models/hive_models/user.dart';
import '../models/response_models/meetup.dart';
import '../models/response_models/payment_intent_model.dart';
import '../services/dialog_service.dart';

class PaymentViewModel extends BaseViewModel {
  IAPIService get _apiService => locator<IAPIService>();
  IDialogService get _dialogService => locator<IDialogService>();
  GlobalService get _globalService => locator<GlobalService>();
  Payment? payment;
  bool get isBusy => busy;
  SecureMeetupAdminViewModel get _meetupModel =>
      locator<SecureMeetupAdminViewModel>();
  // Controllers
  final amountController = TextEditingController();
  Meetup? meetup;
  User? user;
  void initializePaymets(Meetup meetup, User user) {
    this.meetup = meetup;
    this.user = user;
  }

  Future<void> payCustom() async {
    final amount = int.tryParse(amountController.text) ?? 0;
    if (amount < 20) {
      _dialogService.showApiError(
          ErrorResponse(errorCode: 'VAL01', message: 'Minimum fee is ₨ 20'));

      return;
    }
    await pay(amount);
  }

  Future<bool> addPayment(int amount) async {
    var payRes = await _apiService.addPayment(Payment(
        userId: user!.userId, amount: amount, meetupId: meetup!.meetupId));
    if (payRes.errorCode == "PA0004") {
      payment = payRes.dataAs(Payment.fromJson);
      // The API records the payment and meetup status together after checking Stripe.
      _meetupModel.payment = payment;
      _meetupModel.isLock();
      _meetupModel.notifyListeners();
      return true;
    } else {
      return false;
    }
  }

  Future<void> pay(int amount) => _payInternal(amount);

  // ─────────────────────────  PRIVATE
  Future<void> _payInternal(int amount) async {
    if (busy) return;
    if (meetup?.isFreeAdoption == true) {
      await _dialogService.showSuccess(
          text: 'Free Adoption • No Payment Required');
      return;
    }
    await setBusy(true);
    try {
      loading(true);
      if (meetup?.meetupId == null ||
          user == null ||
          amount < 20 ||
          amount > 1000000) {
        await _dialogService.showApiError(ErrorResponse(
            errorCode: 'PAYMENT_INVALID',
            message:
                'Choose a meetup and an amount between Rs 20 and Rs 1,000,000.'));
        return;
      }
      if (kIsWeb ||
          defaultTargetPlatform != TargetPlatform.android &&
              defaultTargetPlatform != TargetPlatform.iOS) {
        await _dialogService.showApiError(ErrorResponse(
            errorCode: 'PAYMENT_PLATFORM',
            message: 'Card payments are available in the Android or iOS app.'));
        return;
      }
      if (PUBLISH_KEY.isEmpty) {
        await _dialogService.showApiError(ErrorResponse(
            errorCode: 'PAYMENT_UNAVAILABLE',
            message:
                'Payments are unavailable. Please contact the administrator.'));
        return;
      }

      /// 1️⃣  Ask *your* backend for a PaymentIntent
      final intentRes = await _apiService.createPaymentIntent(
        PaymentIntentRequest(amount: amount, meetupId: meetup!.meetupId ?? ""),
      );

      if (intentRes.errorCode != 'PA0004' || intentRes.data == null) {
        _dialogService.showApiError(ErrorResponse(
            errorCode: "500",
            message: 'Could Not Start Payment try Again Later'));
        loading(false);
        return;
      }

      final rawIntentData = intentRes.data;
      if (rawIntentData is Map) {
        final isWaived = rawIntentData['waived'] == true ||
            rawIntentData['is_free'] == true ||
            rawIntentData['payment_status']?.toString().toLowerCase() ==
                'waived';
        if (isWaived) {
          meetup?.paymentStatus = 'waived';
          meetup?.paymentAmount = 0;
          meetup?.petIsFree = true;
          _meetupModel.isLock();
          _meetupModel.notifyListeners();
          notifyListeners();
          loading(false);
          await _dialogService.showSuccess(
              text: 'Free Adoption • No Payment Required');
          return;
        }
      }

      final clientSecret =
          intentRes.dataAs(PaymentIntentResponse.fromJson).clientSecret;

      /// 2️⃣  Initialise the PaymentSheet (no BuildContext needed)
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: clientSecret,
          merchantDisplayName: 'PetMatch AI',
        ),
      );

      /// 3️⃣  Present the sheet to user
      try {
        await Stripe.instance.presentPaymentSheet();

        /// 4️⃣  Persist payment in your DB
        final recorded = await addPayment(amount);
        if (!recorded) {
          await _dialogService.showApiError(ErrorResponse(
              errorCode: 'PAYMENT_RECORD',
              message:
                  'Payment was confirmed, but the meetup record could not be updated. Refresh before trying again.'));
          return;
        }

        /// 5️⃣  Beautiful success dialog
        await _dialogService.showSuccess(
            text: 'Payment Successful\n ₨ $amount has been charged.');
      } on StripeException catch (e) {
        _dialogService.showApiError(ErrorResponse(
            errorCode: "500",
            message: e.error.message ?? 'Payment cancelled.'));
      } catch (e, s) {
        _globalService.logError('Stripe sheet error', e.toString(), s);
        _dialogService.showApiError(ErrorResponse(
            errorCode: "500",
            message: 'Payment cancelled. \n Try Again later'));
      }
    } catch (e, s) {
      _globalService.logError('Payment failed', e.toString(), s);
      await _dialogService.showApiError(ErrorResponse(
          errorCode: 'PAYMENT_FAILED',
          message:
              'Could not complete payment. Check your connection and refresh the meetup before retrying.'));
    } finally {
      await setBusy(false);
      loading(false);
    }
  }
}
