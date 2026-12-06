import 'package:flutter/material.dart';
import 'package:project/services/auth_service.dart';
import 'package:project/utils/resources/app_color.dart';
import 'package:project/utils/resources/app_routes.dart';
import 'package:project/widgets/custom_elevated_button.dart';
import 'package:project/widgets/custom_text_field.dart';

class ChangePassword extends StatefulWidget {
  const ChangePassword({super.key});

  @override
  State<ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends State<ChangePassword> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _resetToken;
  bool _initialized = false;
  bool _loading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map && args['resetToken'] is String) {
      _resetToken = args['resetToken'] as String;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.popUntil(context, (route) => route.isFirst);
      });
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.length < 8 ||
        !RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      return 'Use 8+ characters, one uppercase letter and one number';
    }
    return null;
  }

  String? _validateConfirm(String? value) {
    if (value != _passwordController.text) return 'Passwords do not match';
    return null;
  }

  Future<void> _changePassword() async {
    if (_loading || _resetToken == null) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _loading = true);
    final result = await AuthService.instance.resetPassword(
      resetToken: _resetToken!,
      newPassword: _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _loading = false);

    if (!result.isSuccess) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(result.error!)));
      return;
    }

    Navigator.pushReplacementNamed(context, AppRoutes.passwordDone);
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height;
    return Scaffold(
      backgroundColor: AppColor.goldColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: height * 0.07),
                Text(
                  "Change Password",
                  style: TextStyle(
                    color: AppColor.blackColor,
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  "Choose a new password for your account.",
                  style: TextStyle(color: AppColor.grayColor, fontSize: 15),
                ),
                SizedBox(height: height * 0.04),
                CustomTextField(
                  hintText: "New password",
                  controller: _passwordController,
                  keyboardType: TextInputType.visiblePassword,
                  isPassword: true,
                  validator: _validatePassword,
                ),
                SizedBox(height: height * 0.02),
                CustomTextField(
                  hintText: "Confirm password",
                  controller: _confirmController,
                  keyboardType: TextInputType.visiblePassword,
                  isPassword: true,
                  validator: _validateConfirm,
                ),
                SizedBox(height: height * 0.03),
                CustomElevatedButton(
                  text: "Change Password",
                  onPressed: _changePassword,
                  isLoading: _loading,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
