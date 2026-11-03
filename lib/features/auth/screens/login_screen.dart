import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/features/auth/screens/signup_screen.dart';
import 'package:onedistrict/features/auth/screens/forgot_password_screen.dart';
import 'package:onedistrict/features/home/screens/home_screen.dart';
import 'package:onedistrict/features/test_home/screens/test_home_screen.dart';
import 'package:onedistrict/features/location/services/phone_entry_location.dart';

class LoginScreen extends StatefulWidget {
  /// When true (used by the login gate), a successful login pops back to the
  /// caller instead of navigating to the Home screen.
  final bool popOnSuccess;

  const LoginScreen({super.key, this.popOnSuccess = false});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
final phoneController = TextEditingController();
  final passwordController = TextEditingController();

  bool loading = false;
  bool _obscureLoginPass = true;

  /// Latch for the location prompt: it fires the first time a full phone
  /// number is typed, so the permission dialog is never repeated while the
  /// user edits the same field.
  bool _locationRequested = false;

  @override
  void initState() {
    super.initState();
    phoneController.addListener(_onPhoneChanged);
  }

  @override
  void dispose() {
    phoneController.removeListener(_onPhoneChanged);
    phoneController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  /// The moment the phone number is complete, ask for location permission and
  /// detect where the user is — first thing, before they sign in.
  void _onPhoneChanged() {
    if (!mounted || _locationRequested) return;
    if (phoneController.text.trim().length < 10) return;
    _locationRequested = true;
    requestLocationOnPhoneEntry(context);
  }

  Future<void> login()
  async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    if (!RegExp(r'^[0-9]{10}$')
    .hasMatch(phoneController.text.trim())) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(duration: const Duration(seconds: 3), 
      content: Text(
        tr('enter_valid_phone'),
      ),
    ),
  );
  return;
}
    try {
      setState(() => loading = true);

      final accountExists = await Supabase.instance.client
          .rpc('check_phone_exists', params: {'p_phone': phoneController.text.trim()});

      if (accountExists != true) {
        if (mounted) {
          setState(() => loading = false);
          final goSignup = await _showNoAccountDialog(tr);
          if (goSignup == true && mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => SignupScreen(popOnSuccess: widget.popOnSuccess)),
            );
          }
        }
        return;
      }

      await Supabase.instance.client.auth.signInWithPassword(
email:
    '${phoneController.text.trim()}@onedistrict.app',        password: passwordController.text.trim(),
      );

      if (mounted) {
        if (widget.popOnSuccess) {
          Navigator.pop(context, true);
        } else {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => const TestHomeScreen(),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(tr('error_generic'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  Future<bool?> _showNoAccountDialog(String Function(String) tr) async {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          tr('no_account_found'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(tr('no_account_found_desc')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              tr('cancel'),
              style: const TextStyle(color: Colors.blueGrey, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              tr('create_account'),
              style: const TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

 @override
Widget build(BuildContext context) {
  final tr = Provider.of<LanguageProvider>(context).tr;
  return Scaffold(
    body: Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF2563EB),
 Color(0xFF2563EB),          ],
        ),
      ),
      child: SafeArea(
        child: Stack(
          children: [
            Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              elevation: 10,
              shape: RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.circular(24),
              ),
              child: Padding(
                padding:
                    const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize:
                      MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/images/logo.png',
                      height: 100,
                    ),

                    const SizedBox(
                      height: 20,
                    ),

                    Text(
                      tr('welcome_back'),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),

                    const SizedBox(
                      height: 25,
                    ),

                   TextField(
  controller: phoneController,
  keyboardType: TextInputType.phone,
  decoration: InputDecoration(
    labelText: tr('phone_number'),
    hintText: tr('phone_hint'),
    helperText: tr('enter_valid_phone'),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
    ),
  ),
),
                          
                        
                      

    const SizedBox(
      height: 16,
    ),

    TextField(
      controller: passwordController,
      obscureText: _obscureLoginPass,
      decoration: InputDecoration(
        labelText: tr('password'),
        hintText: tr('password_hint'),
        helperText: tr('password_helper'),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        suffixIcon: IconButton(
          icon: Icon(_obscureLoginPass ? Icons.visibility_off : Icons.visibility),
          onPressed: () => setState(() => _obscureLoginPass = !_obscureLoginPass),
        ),
      ),
    ),

    Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const ForgotPasswordScreen(),
            ),
          );
        },
        child: Text(
          tr('forgot_password'),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    ),

    const SizedBox(height: 16),

    SizedBox(
      width:
          double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed:
            loading
                ? null
                : login,
        style:
            ElevatedButton.styleFrom(
          backgroundColor:
              const Color(
            0xFF2563EB,
          ),
          foregroundColor:
              Colors.white,
        ),
        child: Text(
          loading
              ? tr('loading')
              : tr('login'),
        ),
      ),
    ),

    const SizedBox(
      height: 16,
    ),

    TextButton(
      onPressed: () {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) =>
                SignupScreen(popOnSuccess: widget.popOnSuccess),
          ),
        );
      },
      child: Text(
        tr('create_account'),
      ),
    ),
  ],
),
),
),
),
),
            Positioned(
              top: 8,
              right: 16,
              child: GestureDetector(
                onTap: () {
                  Provider.of<LanguageProvider>(context, listen: false).toggleLanguage();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    Provider.of<LanguageProvider>(context).isHindi ? 'EN' : '\u0939\u093F\u0902\u0926\u0940',
                    style: const TextStyle(
                      color: Color(0xFF2563EB),
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
),
);
}
}
