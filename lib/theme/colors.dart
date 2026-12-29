
import 'package:material_ui/material_ui.dart';

/// Light color scheme used throughout Relit.
const ColorScheme lightColorScheme = ColorScheme(
  brightness: Brightness.light,

  // Primary
  primary: Color(0xFF004635),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFF1F5E4B),
  onPrimaryContainer: Color(0xFF97D5BD),

  // Secondary
  secondary: Color(0xFF4C635A),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFCCE5D9),
  onSecondaryContainer: Color(0xFF51675E),

  // Tertiary
  tertiary: Color(0xFF6D250B),
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFF8B3B20),
  onTertiaryContainer: Color(0xFFFFB7A0),

  // Error
  error: Color(0xFFBA1A1A),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFFDAD5),
  onErrorContainer: Color(0xFF930009),

  // Background and surfaces
  surface: Color(0xFFF5FBF4),
  onSurface: Color(0xFF171D19),
  surfaceDim: Color(0xFFD6DBD5),
  surfaceBright: Color(0xFFF5FBF4),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFF0F5EF),
  surfaceContainer: Color(0xFFEAEFE9),
  surfaceContainerHigh: Color(0xFFE4EAE3),
  surfaceContainerHighest: Color(0xFFDEE4DE),

  // Surface variants
  surfaceVariant: Color(0xFFDBE5DF),
  onSurfaceVariant: Color(0xFF404944),

  // Outlines
  outline: Color(0xFF707974),
  outlineVariant: Color(0xFFBFC9C3),

  // Inverse colors
  inverseSurface: Color(0xFF2C322E),
  onInverseSurface: Color(0xFFEDF2EC),
  inversePrimary: Color(0xFF95D3BB),

  // Other
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
);

/// Dark color scheme used throughout Relit.
const ColorScheme darkColorScheme = ColorScheme(
  brightness: Brightness.dark,

  // Primary
  primary: Color(0xFF95D3BB),
  onPrimary: Color(0xFF00382A),
  primaryContainer: Color(0xFF1F5E4B),
  onPrimaryContainer: Color(0xFF97D5BD),

  // Secondary
  secondary: Color(0xFFB3CCC0),
  onSecondary: Color(0xFF1F352D),
  secondaryContainer: Color(0xFF374E45),
  onSecondaryContainer: Color(0xFFA5BEB3),

  // Tertiary
  tertiary: Color(0xFFFFB59E),
  onTertiary: Color(0xFF5C1902),
  tertiaryContainer: Color(0xFF8B3B20),
  onTertiaryContainer: Color(0xFFFFB7A0),

  // Error
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF690004),
  errorContainer: Color(0xFF930009),
  onErrorContainer: Color(0xFFFFDAD5),

  // Background and surfaces
  surface: Color(0xFF0F1511),
  onSurface: Color(0xFFDEE4DE),
  surfaceDim: Color(0xFF0F1511),
  surfaceBright: Color(0xFF353B36),
  surfaceContainerLowest: Color(0xFF0A0F0C),
  surfaceContainerLow: Color(0xFF171D19),
  surfaceContainer: Color(0xFF1B211D),
  surfaceContainerHigh: Color(0xFF262B27),
  surfaceContainerHighest: Color(0xFF303632),

  // Surface variants
  surfaceVariant: Color(0xFF404944),
  onSurfaceVariant: Color(0xFFBFC9C3),

  // Outlines
  outline: Color(0xFF89938E),
  outlineVariant: Color(0xFF404944),

  // Inverse colors
  inverseSurface: Color(0xFFDEE4DE),
  onInverseSurface: Color(0xFF2C322E),
  inversePrimary: Color(0xFF2B6955),

  // Other
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
);

/// Custom semantic colors not included in Flutter's ColorScheme.
@immutable
class RelitColors extends ThemeExtension<RelitColors> {
  const RelitColors({
    required this.accent,
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
  });

  final Color accent;
  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;

  /// Custom colors for the light theme.
  static const light = RelitColors(
    accent: Color(0xFFD97757),
    success: Color(0xFF006D40),
    onSuccess: Color(0xFFFFFFFF),
    successContainer: Color(0xFF95F7B9),
    onSuccessContainer: Color(0xFF002110),
  );

  /// Custom colors for the dark theme.
  static const dark = RelitColors(
    accent: Color(0xFFD97757),
    success: Color(0xFF79DA9F),
    onSuccess: Color(0xFF00391F),
    successContainer: Color(0xFF00522F),
    onSuccessContainer: Color(0xFF95F7B9),
  );

  @override
  RelitColors copyWith({
    Color? accent,
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
  }) {
    return RelitColors(
      accent: accent ?? this.accent,
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
    );
  }

  @override
  RelitColors lerp(
    covariant RelitColors? other,
    double t,
  ) {
    if (other == null) return this;

    return RelitColors(
      accent: Color.lerp(accent, other.accent, t)!,
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      onSuccessContainer: Color.lerp(
        onSuccessContainer,
        other.onSuccessContainer,
        t,
      )!,
    );
  }
}
