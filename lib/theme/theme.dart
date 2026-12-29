import 'package:material_ui/material_ui.dart';

import 'colors.dart';
import 'text.dart';

/// Central theme configuration for Relit.
abstract final class AppTheme {
  /// Light application theme.
  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      colorScheme: lightColorScheme,
      textTheme: AppTextTheme.textTheme,
      extensions: const [RelitColors.light],
      scaffoldBackgroundColor: lightColorScheme.surface,
      cardTheme: const CardThemeData(elevation: 0),
    );
  }

  /// Dark application theme.
  static ThemeData get dark {
    return ThemeData(
      useMaterial3: true,
      colorScheme: darkColorScheme,
      textTheme: AppTextTheme.textTheme,
      extensions: const [RelitColors.dark],
      scaffoldBackgroundColor: darkColorScheme.surface,
      cardTheme: const CardThemeData(elevation: 0),
    );
  }
}