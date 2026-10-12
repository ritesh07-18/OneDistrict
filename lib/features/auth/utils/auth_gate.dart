import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:onedistrict/features/auth/screens/login_screen.dart';
import 'package:onedistrict/features/auth/screens/signup_screen.dart';
import 'package:onedistrict/l10n/language_provider.dart';

/// Shows a "Login / Create Account" prompt whenever a signed-out user taps a
/// gated feature (profile, add listing, call/WhatsApp a business, book a
/// ticket, grocery, etc). After the user logs in or signs up they are returned
/// to the same screen and this returns `true` so the requested action can
/// continue. Returns `false` if the user dismissed the prompt or stayed signed
/// out.
Future<bool> requireLogin(
  BuildContext context, {
  String? message,
}) async {
  if (Supabase.instance.client.auth.currentUser != null) return true;

  final tr = Provider.of<LanguageProvider>(context, listen: false).tr;
  final action = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          const Icon(Icons.lock_outline, color: Color(0xFF2563EB)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tr('login_create_account'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: Text(
        message?.isNotEmpty == true
            ? message!
            : tr('login_create_account_subtitle'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(
            tr('not_now'),
            style: const TextStyle(color: Colors.blueGrey, fontWeight: FontWeight.w600),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, 'login'),
          child: Text(
            tr('login'),
            style: const TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.w700),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, 'signup'),
          child: Text(
            tr('create_account'),
            style: const TextStyle(color: Color(0xFF2563EB), fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
  if (action == null || !context.mounted) return false;

  final ok = await Navigator.push<bool>(
    context,
    MaterialPageRoute(
      builder: (_) => action == 'signup'
          ? const SignupScreen(popOnSuccess: true)
          : const LoginScreen(popOnSuccess: true),
    ),
  );
  return ok == true && Supabase.instance.client.auth.currentUser != null;
}