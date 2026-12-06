import 'package:flutter/material.dart';
import 'package:project/services/auth_service.dart';
import 'package:project/utils/resources/app_color.dart';
import 'package:project/utils/resources/app_routes.dart';
import 'package:project/widgets/custom_elevated_button.dart';
import 'package:project/widgets/custom_text_field.dart';

class SubSignIn extends StatefulWidget {
  const SubSignIn({super.key});

  @override
  State<SubSignIn> createState() => _SubSignInState();
}

class _SubSignInState extends State<SubSignIn> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Please enter your e-mail';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Enter a valid e-mail address';
    }
    return null;
  }

  Future<void> _continue() async {
    if (_loading || !(_formKey.currentState?.validate() ?? false)) return;
    final email = _emailController.text.trim().toLowerCase();
    setState(() => _loading = true);

    final auth = AuthService.instance;
    final check = await auth.checkPasswordResetEmail(email);
    if (!mounted) return;
    if (!check.isSuccess) {
      setState(() => _loading = false);
      _showMessage(check.error!);
      return;
    }

    final sent = await auth.sendPasswordResetCode(email);
    if (!mounted) return;
    setState(() => _loading = false);
    if (!sent.isSuccess) {
      _showMessage(sent.error!);
      return;
    }

    Navigator.pushNamed(
      context,
      AppRoutes.otpRouteName,
      arguments: {'email': email},
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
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
                SizedBox(height: height * 0.01),
                Text(
                  "Password Recovery",
                  style: TextStyle(
                    color: AppColor.blackColor,
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: height * 0.01),
                Text(
                  "Enter your account e-mail and we will send you a verification code.",
                  style: TextStyle(
                    color: AppColor.grayColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: height * 0.12),
                CustomTextField(
                  hintText: "E-mail",
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  validator: _validateEmail,
                ),
                SizedBox(height: height * 0.03),
                CustomElevatedButton(
                  text: "Continue",
                  onPressed: _continue,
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
