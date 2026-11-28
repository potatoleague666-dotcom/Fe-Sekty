import 'package:flutter/material.dart';
import 'package:project/services/auth_service.dart';
import 'package:project/utils/resources/app_color.dart';
import 'package:project/utils/resources/app_routes.dart';
import 'package:project/widgets/custom_elevated_button.dart';

/// Temporary landing screen after login. It calls /profile/me so the whole
/// chain (token -> API -> DB) can be verified. Replace with the real home.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<AuthResult> _me;

  @override
  void initState() {
    super.initState();
    _me = AuthService.instance.me();
  }

  Future<void> _logout() async {
    await AuthService.instance.logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.loginRouteName,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColor.goldColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        automaticallyImplyLeading: false,
        title: const Text('Home'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: FutureBuilder<AuthResult>(
          future: _me,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final res = snap.data!;
            if (!res.isSuccess) {
              return Center(child: Text(res.error!));
            }
            final u = res.data!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome ${u['name'] ?? u['userName']}',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text('Email: ${u['email']}'),
                Text('User name: ${u['userName']}'),
                Text('Roles: ${(u['roles'] as List?)?.join(', ') ?? '-'}'),
                const Spacer(),
                CustomElevatedButton(text: 'Log out', onPressed: _logout),
              ],
            );
          },
        ),
      ),
    );
  }
}
