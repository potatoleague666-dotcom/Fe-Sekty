import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pinput/pinput.dart';
import 'package:project/services/auth_service.dart';
import 'package:project/utils/resources/app_color.dart';
import 'package:project/utils/resources/app_routes.dart';
import 'package:project/widgets/custom_elevated_button.dart';

class Otp extends StatefulWidget {
  const Otp({super.key});

  @override
  State<Otp> createState() => _OtpState();
}

class _OtpState extends State<Otp> {
  final TextEditingController otpController = TextEditingController();
  int remainingSeconds = 45;
  Timer? timer;
  String? email;
  bool _initialized = false;
  bool _verifying = false;
  bool _resending = false;

  final defaultPinTheme = PinTheme(
    width: 60,
    height: 60,
    textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
    decoration: BoxDecoration(
      color: AppColor.goldColor,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColor.blackColor, width: 3),
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map && args['email'] is String) {
      email = args['email'] as String;
      _startTimer();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context);
      });
    }
  }

  void _startTimer() {
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (remainingSeconds > 0) {
        setState(() => remainingSeconds--);
      } else {
        timer.cancel();
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    otpController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _verify() async {
    final accountEmail = email;
    final code = otpController.text.trim();
    if (_verifying || accountEmail == null) return;
    if (!RegExp(r'^\d{4}$').hasMatch(code)) {
      _showMessage('Please enter the complete 4-digit code.');
      return;
    }

    setState(() => _verifying = true);
    final result = await AuthService.instance.verifyPasswordResetCode(
      email: accountEmail,
      code: code,
    );
    if (!mounted) return;
    setState(() => _verifying = false);

    if (!result.isSuccess) {
      _showMessage(result.error!);
      return;
    }

    final resetToken = result.data?['resetToken']?.toString();
    if (resetToken == null || resetToken.isEmpty) {
      _showMessage('The server did not return a password reset token.');
      return;
    }

    timer?.cancel();
    Navigator.pushNamed(
      context,
      AppRoutes.changePassword,
      arguments: {'resetToken': resetToken},
    );
  }

  Future<void> _resend() async {
    final accountEmail = email;
    if (_resending || accountEmail == null || remainingSeconds > 0) return;
    setState(() => _resending = true);
    final result = await AuthService.instance.sendPasswordResetCode(accountEmail);
    if (!mounted) return;
    setState(() => _resending = false);
    if (!result.isSuccess) {
      _showMessage(result.error!);
      return;
    }
    otpController.clear();
    setState(() => remainingSeconds = 45);
    _startTimer();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: AppColor.goldColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Enter the 4-digit code',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 23,
                    color: AppColor.blackColor,
                  ),
                ),
                SizedBox(height: height * 0.01),
                Text(
                  email == null
                      ? 'Loading account…'
                      : 'A verification code was sent to $email',
                  style: TextStyle(
                    color: AppColor.grayColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                SizedBox(height: height * 0.15),
                Pinput(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  length: 4,
                  controller: otpController,
                  defaultPinTheme: defaultPinTheme,
                  keyboardType: TextInputType.number,
                  onCompleted: (_) => _verify(),
                ),
                SizedBox(height: height * 0.05),
                CustomElevatedButton(
                  text: 'Verify',
                  onPressed: _verify,
                  isLoading: _verifying,
                ),
                SizedBox(height: height * 0.05),
                Center(
                  child: TextButton(
                    onPressed: remainingSeconds == 0 && !_resending
                        ? _resend
                        : null,
                    child: Text(
                      _resending
                          ? 'Sending…'
                          : remainingSeconds > 0
                              ? 'Resend Code in 00:${remainingSeconds.toString().padLeft(2, '0')}'
                              : 'Resend Code',
                      style: TextStyle(
                        color: AppColor.grayColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
