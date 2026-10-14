import 'package:flutter/material.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/l10n/language_provider.dart';

class ResetPasswordAdminScreen extends StatefulWidget {
  const ResetPasswordAdminScreen({super.key});

  @override
  State<ResetPasswordAdminScreen> createState() => _ResetPasswordAdminScreenState();
}

class _ResetPasswordAdminScreenState extends State<ResetPasswordAdminScreen> {
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmController = TextEditingController();

  bool loading = false;
  bool _obscurePass = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    phoneController.dispose();
    passwordController.dispose();
    confirmController.dispose();
    super.dispose();
  }

  Future<void> resetPassword() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    final phone = phoneController.text.trim();
    final password = passwordController.text.trim();
    final confirm = confirmController.text.trim();

    if (!RegExp(r'^[0-9]{10}$').hasMatch(phone)) {
      _toast(tr('enter_valid_phone'));
      return;
    }
    if (password.length < 6) {
      _toast(tr('password_too_short'));
      return;
    }
    if (password != confirm) {
      _toast(tr('passwords_dont_match'));
      return;
    }

    setState(() => loading = true);
    try {
      final ok = await Supabase.instance.client.rpc(
        'admin_reset_password',
        params: {
          'p_phone': phone,
          'p_password': password,
        },
      );
      if (!mounted) return;
      if (ok == true) {
        _toast(tr('password_reset_success'));
        phoneController.clear();
        passwordController.clear();
        confirmController.clear();
      } else {
        _toast(tr('user_not_found'));
      }
    } catch (e) {
      if (!mounted) return;
      final raw = e.toString();
      final msg = raw.contains('UNAUTHORIZED') || raw.contains('Not authorized')
          ? tr('reset_not_authorized')
          : tr('reset_failed');
      _toast(msg);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final tr = Provider.of<LanguageProvider>(context).tr;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('reset_password_admin')),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: Color(0xFF2563EB)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr('reset_password_admin_desc'),
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: tr('phone_number'),
                hintText: tr('phone_hint'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: _obscurePass,
              decoration: InputDecoration(
                labelText: tr('new_password'),
                hintText: tr('new_password_hint'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                suffixIcon: IconButton(
                  icon: Icon(_obscurePass ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _obscurePass = !_obscurePass),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: confirmController,
              obscureText: _obscureConfirm,
              decoration: InputDecoration(
                labelText: tr('confirm_password'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                suffixIcon: IconButton(
                  icon: Icon(_obscureConfirm ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: loading ? null : resetPassword,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                ),
                icon: loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: OneDistrictThreeDotLoader(
                          dotSize: 5,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.lock_reset),
                label: Text(loading ? tr('loading') : tr('reset_password')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}