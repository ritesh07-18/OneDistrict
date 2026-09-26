import 'package:flutter/material.dart';

/// OneDistrict brand + semantic color tokens.
///
/// Screens should prefer `Theme.of(context).colorScheme` for surface/text
/// colors (so both light and dark mode stay readable) and these tokens for
/// the brand/semantic accents. Avoid raw `Colors.black`, `Colors.white` or
/// `Colors.grey` on dynamic surfaces — they break contrast in dark mode.
class AppColors {
  AppColors._();

  // Brand
  static const Color primary = Color(0xFF2563EB);
  static const Color primaryLight = Color(0xFF60A5FA);
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFD97706);
  static const Color danger = Color(0xFFEF4444);
  static const Color info = Color(0xFF7C3AED);
  static const Color teal = Color(0xFF0D9488);
  static const Color purple = Color(0xFF8B5CF6);

  /// Savings/offer accent. Shares the success green on purpose — a discount is
  /// a good-news number.
  static const Color discount = Color(0xFF16A34A);

  /// Brand-consistent primary for buttons/bars (blue).
  static Color primaryOf(BuildContext context) => Theme.of(context).colorScheme.primary;

  /// Secondary text color that follows the theme (grey-ish, readable on
  /// both light and dark surfaces).
  static Color textSecondary(BuildContext context) =>
      Theme.of(context).colorScheme.onSurfaceVariant;

  /// Border/divider color that stays visible in both themes.
  static Color border(BuildContext context) => Theme.of(context).colorScheme.outline;

  static Color chipBorder(BuildContext context) =>
      Theme.of(context).colorScheme.outlineVariant;

  /// Semantic status colors that stay readable on both light AND dark
  /// surfaces (picked per brightness for sufficient contrast).
  static Color statusPending(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFFBBF24)
          : const Color(0xFFD97706);

  static Color statusReviewed(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF60A5FA)
          : const Color(0xFF2563EB);

  static Color statusFulfilled(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF4ADE80)
          : const Color(0xFF16A34A);

  static Color statusCancelled(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFFF87171)
          : const Color(0xFFDC2626);

  static Color statusDefault(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF9CA3AF)
          : const Color(0xFF6B7280);

  /// Tint background for a status chip (light version of the text color so
  /// the chip is visible on both light and dark cards).
  static Color statusTint(BuildContext context, Color statusColor) =>
      statusColor.withValues(alpha: 0.14);
}