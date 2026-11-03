import 'package:flutter/material.dart';

/// Design tokens and color system for [TestHomeScreen].
/// Strictly enforces the 3-color primary design system:
/// - Deep Navy Blue: #0B2463
/// - Black: #171717
/// - White: #FFFFFF
class TestColors {
  const TestColors._();

  static const Color navy = Color(0xFF0B2463);
  static const Color black = Color(0xFF171717);
  static const Color white = Color(0xFFFFFFFF);

  // Surface & neutral grays
  static const Color background = Color(0xFFF8FAFC);
  static const Color cardBorder = Color(0xFFE2E8F0);
  static const Color textMuted = Color(0xFF64748B);
  static const Color inputBackground = Color(0xFFF1F5F9);
  static const Color divider = Color(0xFFEEF2F6);
  static const Color activeIndicator = Color(0xFF0B2463);
  static const Color inactiveTab = Color(0xFF737373);
}

class TestTypography {
  const TestTypography._();

  static const TextStyle headerLogo = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w900,
    color: TestColors.white,
    letterSpacing: 0.5,
  );

  static const TextStyle headerTagline = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: Color(0xFFE2E8F0),
    letterSpacing: 0.2,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w800,
    color: TestColors.black,
    letterSpacing: -0.3,
  );

  static const TextStyle cardTitle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: TestColors.black,
  );

  static const TextStyle bodyText = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: TestColors.black,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: TestColors.textMuted,
  );
}

class TestDecorations {
  const TestDecorations._();

  static List<BoxShadow> get cardShadow => [
        const BoxShadow(
          color: Color(0x0A0B2463),
          blurRadius: 10,
          offset: Offset(0, 4),
          spreadRadius: 0,
        ),
      ];

  static List<BoxShadow> get floatingShadow => [
        const BoxShadow(
          color: Color(0x1A0B2463),
          blurRadius: 16,
          offset: Offset(0, 6),
          spreadRadius: 0,
        ),
      ];
}
