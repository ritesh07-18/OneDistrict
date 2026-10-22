import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import 'package:onedistrict/l10n/language_provider.dart';
import 'package:onedistrict/core/widgets/one_district_three_dot_loader.dart';
import 'package:onedistrict/features/auth/screens/login_screen.dart';
import 'package:onedistrict/features/home/screens/home_screen.dart';
import 'package:onedistrict/features/location/services/phone_entry_location.dart';
import 'package:onedistrict/features/profile/screens/privacy_policy_screen.dart';
import 'package:onedistrict/features/profile/screens/terms_screen.dart';
class SignupScreen extends StatefulWidget {
  /// When true (used by the login gate), a successful signup pops back to the
  /// caller instead of navigating to the Home screen.
  final bool popOnSuccess;

  const SignupScreen({super.key, this.popOnSuccess = false});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final nameController = TextEditingController();
final phoneController = TextEditingController();  final passwordController = TextEditingController();

  bool loading = false;
  bool acceptedTerms = false;
  bool _obscureSignupPass = true;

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
    nameController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  /// The moment the phone number is complete, ask for location permission and
  /// detect where the user is — first thing, before they sign up.
  void _onPhoneChanged() {
    if (!mounted || _locationRequested) return;
    if (phoneController.text.trim().length < 10) return;
    _locationRequested = true;
    requestLocationOnPhoneEntry(context);
  }

  Future<void> signUp() async {
    final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
    if (!acceptedTerms) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(tr('accept_terms_error'))),
        );
      }
      return;
    }

    final phone = phoneController.text.trim();
    if (!RegExp(r'^[0-9]{10}$').hasMatch(phone)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(duration: const Duration(seconds: 3), content: Text(tr('enter_valid_phone'))),
        );
      }
      return;
    }

    try {
      setState(() => loading = true);

      final accountExists = await Supabase.instance.client
          .rpc('check_phone_exists', params: {'p_phone': phone});

      if (accountExists == true) {
        if (mounted) {
          await _showAlreadyRegisteredDialog(tr);
        }
        return;
      }

      final authResponse =
          await Supabase.instance.client.auth.signUp(
email:
    '$phone@onedistrict.app',        password: passwordController.text.trim(),
      );

      final user = authResponse.user;

      if (user == null || (user.identities?.isEmpty ?? false)) {
        final exists = await Supabase.instance.client
            .rpc('check_phone_exists', params: {'p_phone': phone});
        if (mounted) {
          if (exists == true) {
            await _showAlreadyRegisteredDialog(tr);
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(duration: const Duration(seconds: 3), content: Text(tr('error_generic'))),
            );
          }
        }
        return;
      }

      {
        await Supabase.instance.client
            .from('profiles')
            .insert({
          'id': user.id,
          'name': nameController.text.trim(),
'phone': phone,        });

       if (mounted) {
  if (widget.popOnSuccess) {
    Navigator.pop(context, true);
  } else {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => const HomeScreen(),
      ),
      (route) => false,
    );
  }
}
      }
    } catch (e) {
      if (mounted) {
        if (_isAlreadyRegisteredError(e)) {
          await _showAlreadyRegisteredDialog(tr);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(duration: const Duration(seconds: 3), content: Text(tr('error_generic'))),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  bool _isAlreadyRegisteredError(Object error) {
    if (error is! AuthException) return false;
    final code = (error.code ?? '').toLowerCase();
    final message = error.message.toLowerCase();
    const knownCodes = [
      'user_already_exists',
      'email_exists',
      'user_already_registered',
      'phone_exists',
    ];
    return knownCodes.any(code.contains) ||
        message.contains('already registered') ||
        message.contains('already exists');
  }

  Future<void> _showAlreadyRegisteredDialog(String Function(String) tr) async {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          tr('phone_already_registered'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(tr('phone_already_registered_desc')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              tr('cancel'),
              style: const TextStyle(color: Colors.blueGrey, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => LoginScreen(popOnSuccess: widget.popOnSuccess),
                ),
              );
            },
            child: Text(
              tr('login'),
              style: const TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  TapGestureRecognizer _tap(Widget screen) => TapGestureRecognizer()
    ..onTap = () {
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    };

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
            Color(0xFF2563EB),
          ],
        ),
      ),
      child: SafeArea(
        child: Center(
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
                      tr('welcome_to_onedistrict'),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),

                    const SizedBox(
                      height: 25,
                    ),

                    TextField(
                      controller:
                          nameController,
                      decoration:
                          InputDecoration(
                        labelText: tr('name'),
                        hintText:
                            tr('name_hint'),
                        helperText:
                            tr('name_helper'),
                        border:
                            OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(
                            12,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                   TextField(
  controller:
      phoneController,
  keyboardType:
      TextInputType.phone,
  decoration:
      InputDecoration(
    labelText: tr('phone_number'),
    hintText: tr('phone_hint'),
    helperText: tr('enter_valid_phone'),
                        border:
                            OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(
                            12,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    TextField(
                      controller:
                          passwordController,
                      obscureText: _obscureSignupPass,
                      decoration:
                          InputDecoration(
                        labelText:
                            tr('password'),
                        hintText:
                            tr('password_signup_hint'),
                        helperText:
                            tr('password_signup_helper'),
                        border:
                            OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(
                            12,
                          ),
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(_obscureSignupPass ? Icons.visibility_off : Icons.visibility),
                          onPressed: () => setState(() => _obscureSignupPass = !_obscureSignupPass),
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 24,
                    ),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          value: acceptedTerms,
                          onChanged: (value) {
                            setState(() => acceptedTerms = value ?? false);
                          },
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: GestureDetector(
                              onTap: () {
                                setState(() => acceptedTerms = !acceptedTerms);
                              },
                              child: RichText(
                                text: TextSpan(
                                  style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                                  children: [
                                    TextSpan(
                                      text: tr('accept_terms_prefix'),
                                    ),
                                    const TextSpan(text: ' '),
                                    TextSpan(
                                      text: tr('privacy'),
                                      style: const TextStyle(
                                        color: Color(0xFF2563EB),
                                        fontWeight: FontWeight.w600,
                                        decoration: TextDecoration.underline,
                                      ),
                                      recognizer: _tap(PrivacyPolicyScreen()),
                                    ),
                                    const TextSpan(text: ' '),
                                    TextSpan(
                                      text: tr('accept_terms_and'),
                                    ),
                                    const TextSpan(text: ' '),
                                    TextSpan(
                                      text: tr('terms'),
                                      style: const TextStyle(
                                        color: Color(0xFF2563EB),
                                        fontWeight: FontWeight.w600,
                                        decoration: TextDecoration.underline,
                                      ),
                                      recognizer: _tap(TermsScreen()),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(
                      height: 16,
                    ),

                    SizedBox(
                      width:
                          double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed:
                            loading
                                ? null
                                : signUp,
                        style:
                            ElevatedButton.styleFrom(
                          backgroundColor:
                              const Color(
                            0xFF2563EB,
                          ),
                          foregroundColor:
                              Colors.white,
                        ),
                        child: loading
                            ? const OneDistrictThreeDotLoader(
                                color: Colors.white,
                              )
                            : Text(
                                tr('create_account'),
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
                                LoginScreen(popOnSuccess: widget.popOnSuccess),
                          ),
                        );
                      },
                      child: Text(
                        tr('already_user'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
}
