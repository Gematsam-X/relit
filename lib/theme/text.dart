
import 'package:material_ui/material_ui.dart';

/// Defines the typography used throughout Relit.
abstract final class AppTextTheme {
  /// Font used for editorial headlines.
  static const String _serif = 'Instrument Serif';

  /// Font used for general interface elements.
  static const String _sans = 'Instrument Sans';

  /// Font used for dates, codes and tabular information.
  static const String _mono = 'Spline Sans Mono';

  /// Complete Material 3 text theme.
  static const TextTheme textTheme = TextTheme(
    // Display
    displayLarge: TextStyle(
      fontFamily: _serif,
      fontSize: 44,
      fontWeight: FontWeight.w400,
      height: 48 / 44,
      letterSpacing: -0.5,
    ),

    // Headlines
    headlineLarge: TextStyle(
      fontFamily: _serif,
      fontSize: 36,
      fontWeight: FontWeight.w400,
      height: 42 / 36,
      letterSpacing: -0.25,
    ),

    headlineMedium: TextStyle(
      fontFamily: _serif,
      fontSize: 24,
      fontWeight: FontWeight.w400,
      height: 30 / 24,
    ),

    headlineSmall: TextStyle(
      fontFamily: _sans,
      fontSize: 20,
      fontWeight: FontWeight.w600,
      height: 26 / 20,
      letterSpacing: -0.1,
    ),

    // Titles
    titleLarge: TextStyle(
      fontFamily: _sans,
      fontSize: 18,
      fontWeight: FontWeight.w600,
      height: 24 / 18,
    ),

    titleMedium: TextStyle(
      fontFamily: _sans,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 22 / 16,
      letterSpacing: 0.1,
    ),

    titleSmall: TextStyle(
      fontFamily: _sans,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 20 / 14,
      letterSpacing: 0.1,
    ),

    // Body
    bodyLarge: TextStyle(
      fontFamily: _sans,
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 24 / 16,
      letterSpacing: 0.15,
    ),

    bodyMedium: TextStyle(
      fontFamily: _sans,
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 20 / 14,
      letterSpacing: 0.2,
    ),

    bodySmall: TextStyle(
      fontFamily: _sans,
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 18 / 12,
      letterSpacing: 0.25,
    ),

    // Labels
    labelLarge: TextStyle(
      fontFamily: _sans,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 20 / 14,
      letterSpacing: 0.1,
    ),

    labelMedium: TextStyle(
      fontFamily: _sans,
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 16 / 12,
      letterSpacing: 0.3,
    ),

    labelSmall: TextStyle(
      fontFamily: _sans,
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 14 / 12,
      letterSpacing: 0.4,
    ),
  );

  /// Monospaced text styles for dates and reference codes.
  static const TextStyle monoMedium = TextStyle(
    fontFamily: _mono,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 18 / 13,
  );

  static const TextStyle monoSmall = TextStyle(
    fontFamily: _mono,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 16 / 12,
    letterSpacing: 0.2,
  );
}
