import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:petadoption/services/navigation_service.dart';
import 'package:petadoption/helpers/locator.dart';
import '../custom_widgets/date_time_part.dart';
import '../models/error_models/error_reponse.dart';
import '../models/message.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';

class DialogService implements IDialogService {
  NavigationService get _navigationService => locator<NavigationService>();

  TextEditingController amountController = TextEditingController(text: '0.00');
  OverlayEntry? overlayEntry;
  bool isDot = false;
  int dotCount = 0;

  @override
  Future<bool> showAlertDialog(Message message) async {
    var isLoader = EasyLoading.isShow ? true : false;
    if (isLoader) {
      await EasyLoading.dismiss();
    }

    var res = await showDialog<bool>(
          context: _navigationService.navigatorKey.currentContext!,
          barrierDismissible: false,
          builder: (BuildContext dialogContext) => PopScope(
            canPop: false,
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 340),
                  padding:
                      const EdgeInsets.symmetric(vertical: 26, horizontal: 24),
                  decoration: BoxDecoration(
                    color: Colors.brown.shade100,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.brown.shade300.withValues(alpha: 0.5),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                    border:
                        Border.all(color: Colors.brown.shade400, width: 1.5),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.brown.shade700,
                          boxShadow: [
                            BoxShadow(
                              color:
                                  Colors.brown.shade900.withValues(alpha: 0.7),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            )
                          ],
                        ),
                        padding: const EdgeInsets.all(16),
                        child: const Icon(
                          Icons.pets,
                          size: 44,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (message.title.isNotEmpty) ...[
                        Text(
                          message.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.brown.shade900,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        message.description,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.brown.shade900,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () =>
                                  _navigationService.popDialog(result: false),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.brown.shade200,
                                foregroundColor: Colors.brown.shade900,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                              ),
                              child: Text(
                                message.cancelText,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () =>
                                  _navigationService.popDialog(result: true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.brown.shade700,
                                foregroundColor: Colors.white,
                                elevation: 2,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                              ),
                              child: Text(
                                message.okText,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ) ??
        false;

    if (isLoader) {
      await EasyLoading.show(status: 'Loading...');
    }
    return res;
  }

  @override
  Future<bool> showAlert(Message message) async {
    var isLoader = EasyLoading.isShow ? true : false;
    if (isLoader) {
      await EasyLoading.dismiss();
    }

    var res = await showDialog<bool>(
          context: _navigationService.navigatorKey.currentContext!,
          barrierDismissible: false,
          builder: (BuildContext dialogContext) => PopScope(
            canPop: false,
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 340),
                  padding:
                      const EdgeInsets.symmetric(vertical: 26, horizontal: 24),
                  decoration: BoxDecoration(
                    color: Colors.brown.shade100,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.brown.shade300.withValues(alpha: 0.5),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                    border:
                        Border.all(color: Colors.brown.shade400, width: 1.5),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.brown.shade700,
                          boxShadow: [
                            BoxShadow(
                              color:
                                  Colors.brown.shade900.withValues(alpha: 0.7),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            )
                          ],
                        ),
                        padding: const EdgeInsets.all(16),
                        child: const Icon(
                          Icons.pets,
                          size: 44,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (message.title.isNotEmpty) ...[
                        Text(
                          message.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.brown.shade900,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        message.description,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.brown.shade900,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () =>
                              _navigationService.popDialog(result: true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.brown.shade700,
                            foregroundColor: Colors.white,
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: Text(
                            message.okText,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ) ??
        false;

    if (isLoader) {
      await EasyLoading.show(status: 'Loading...');
    }
    return res;
  }

  @override
  Future<bool> showApiError(dynamic dynamicRes) async {
    String message =
        "Your form failed to send. Please try again in a few minutes.";

    if (dynamicRes is Map) {
      message = dynamicRes['message']?.toString() ?? message;
    } else if (dynamicRes is ErrorResponse) {
      message = dynamicRes.message ?? message;
    } else if (dynamicRes is String) {
      try {
        if (dynamicRes.trim().startsWith('{') &&
            dynamicRes.trim().endsWith('}')) {
          final decoded = jsonDecode(dynamicRes);
          if (decoded is Map) {
            message = decoded['message']?.toString() ?? dynamicRes;
          }
        } else {
          message = dynamicRes;
        }
      } catch (_) {
        message = dynamicRes;
      }
    }

    FocusScope.of(_navigationService.navigatorKey.currentContext!).unfocus();
    await showCustomPetDialog(message);
    return false;
  }

  @override
  Future<void> showToast(Message message) async {
    await showCustomPetDialog(message.description);
  }

  @override
  Future<int> showSelect(Message message) async {
    var isLoader = EasyLoading.isShow ? true : false;
    if (isLoader) {
      await EasyLoading.dismiss();
    }

    var res = await showBarModalBottomSheet<int>(
          context: _navigationService.navigatorKey.currentContext!,
          backgroundColor: Colors.transparent,
          builder: (context) => Container(
            color: Colors.white,
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: 600,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      message.description,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.black,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Divider(),
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: message.items!.length,
                      itemBuilder: (BuildContext context, int index) {
                        return ListTile(
                          title: Text(message.items![index]!),
                          onTap: () {
                            _navigationService.popDialog(result: index);
                          },
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ) ??
        -1;

    if (isLoader) {
      await EasyLoading.show(status: 'Loading...');
    }

    return res;
  }

  @override
  Future<void> showSuccess(
      {String text =
          'You’re all set. Thanks for signing up with us!'}) async {
    await showCustomPetDialog(text);
  }

  @override
  Future<DateTime?> showDateTimePicker({
    DateTime? initialDateTime,
    bool barrierDismissible = false,
  }) async {
    return await showDialog<DateTime?>(
      context: _navigationService.navigatorKey.currentContext!,
      barrierDismissible: barrierDismissible,
      builder: (_) => PopScope(
        canPop: barrierDismissible,
        child: DateTimePickerDialog(
          initialDateTime: initialDateTime ?? DateTime.now(),
        ),
      ),
    );
  }

  @override
  void showBeautifulToast(String message) {
    String cleanMessage = message;
    try {
      if (message.trim().startsWith('{') && message.trim().endsWith('}')) {
        final decoded = jsonDecode(message);
        if (decoded is Map && decoded['message'] != null) {
          cleanMessage = decoded['message'].toString();
        }
      }
    } catch (_) {}

    showCustomPetDialog(cleanMessage);
  }

  @override
  Future<void> showErrorHandlingDialog(String errorMessage) async {
    await showCustomPetDialog(errorMessage);
  }

  @override
  Future<void> showGlassyErrorDialog(String errorText) async {
    await showCustomPetDialog(errorText);
  }

  @override
  Future<void> showCustomPetDialog(String messageText) async {
    if (EasyLoading.isShow) {
      await EasyLoading.dismiss();
    }
    final context = _navigationService.navigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) {
        Future.delayed(const Duration(seconds: 2), () {
          if (dialogContext.mounted) {
            Navigator.of(dialogContext).maybePop();
          }
        });

        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 340),
              padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 24),
              decoration: BoxDecoration(
                color: Colors.brown.shade100,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.brown.shade300.withValues(alpha: 0.5),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
                border: Border.all(color: Colors.brown.shade400, width: 1.5),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.brown.shade700,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.brown.shade900.withValues(alpha: 0.7),
                          blurRadius: 12,
                          offset: const Offset(0, 6),
                        )
                      ],
                    ),
                    padding: const EdgeInsets.all(16),
                    child: const Icon(
                      Icons.pets,
                      size: 48,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    messageText,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: Colors.brown.shade900,
                      height: 1.3,
                      shadows: [
                        Shadow(
                          color: Colors.brown.shade200.withValues(alpha: 0.6),
                          offset: const Offset(1, 1),
                          blurRadius: 1,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Future<bool> showSelectionDialog({required Message message}) async {
    final context = _navigationService.navigatorKey.currentContext!;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: const Color(0xFF5D4037),
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF6D4C41).withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: Colors.brown.shade300.withValues(alpha: 0.6)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.brown.shade800,
                        boxShadow: [
                          BoxShadow(
                            color:
                                Colors.brown.shade900.withValues(alpha: 0.7),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          )
                        ],
                      ),
                      padding: const EdgeInsets.all(12),
                      child: const Icon(
                        Icons.pets,
                        size: 32,
                        color: Color(0xFFFFCC80),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      message.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFFFE0B2),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.brown.shade700.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        message.description,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFFFFF3E0),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (message.cancelText.isNotEmpty)
                          TextButton(
                            onPressed: () {
                              Navigator.of(dialogContext).pop(false);
                            },
                            child: Text(
                              message.cancelText,
                              style: TextStyle(color: Colors.brown.shade300),
                            ),
                          ),
                        const SizedBox(width: 12),
                        TextButton(
                          onPressed: () {
                            Navigator.of(dialogContext).pop(true);
                          },
                          child: const Text(
                            'OK',
                            style: TextStyle(color: Color(0xFFFFCC80)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    return result ?? false;
  }

  @override
  Future<void> showLoading({String message = 'Loading...'}) async {
    await EasyLoading.show(status: message);
  }

  @override
  Future<void> hideLoading() async {
    await EasyLoading.dismiss();
  }
}

abstract class IDialogService {
  Future<void> showLoading({String message = 'Loading...'});
  Future<void> hideLoading();
  Future<bool> showSelectionDialog({required Message message});
  void showBeautifulToast(String message);
  Future<void> showSuccess(
      {String text = 'You’re all set. Thanks for signing up with us!'});
  Future<bool> showAlertDialog(Message message);
  Future<int> showSelect(Message message);
  Future<bool> showAlert(Message message);
  Future<bool> showApiError(dynamic error);
  Future<void> showToast(Message message);
  Future<DateTime?> showDateTimePicker({
    DateTime? initialDateTime,
    bool barrierDismissible = false,
  });
  Future<void> showErrorHandlingDialog(String errorMessage);
  Future<void> showGlassyErrorDialog(String errorText);
  Future<void> showCustomPetDialog(String messageText);
}
