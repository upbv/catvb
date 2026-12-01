import 'package:flutter/material.dart';

class AppTheme {
  // Base const values
  static const _lightWhite = Color(0xFFFFFFFF);
  static const _lightBlack = Color(0xFF000000);
  static const _darkWhite = Color(0xFF1A1A1A);
  static const _darkBlack = Color(0xFFFFFFFF);
  static const lightBg = Color(0xFFFAFAFA);
  static const lightCard = Color(0xFFFFFFFF);
  static const lightBorder = Color(0xFFE5E5E5);
  static const lightTextPrimary = Color(0xFF000000);
  static const lightTextSecondary = Color(0xFF666666);
  static const lightTextTertiary = Color(0xFF999999);

  // Dark theme colors
  static const darkBg = Color(0xFF0D0D0D);
  static const darkCard = Color(0xFF1A1A1A);
  static const darkBorder = Color(0xFF2A2A2A);
  static const darkTextPrimary = Color(0xFFFFFFFF);
  static const darkTextSecondary = Color(0xFF999999);
  static const darkTextTertiary = Color(0xFF666666);

  static bool isDark = false;

  // Dynamic colors - swap in dark mode
  static Color get white => isDark ? _darkWhite : _lightWhite;
  static Color get black => isDark ? _darkBlack : _lightBlack;

  // Profile gradient (same for both themes)
  static const defaultBgGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1a1a2e), Color(0xFF16213e), Color(0xFF0f3460), Color(0xFF1a1a2e)],
  );

  // Resolved colors
  static Color get bg => isDark ? darkBg : lightBg;
  static Color get card => isDark ? darkCard : lightCard;
  static Color get border => isDark ? darkBorder : lightBorder;
  static Color get textPrimary => isDark ? darkTextPrimary : lightTextPrimary;
  static Color get textSecondary => isDark ? darkTextSecondary : lightTextSecondary;
  static Color get textTertiary => isDark ? darkTextTertiary : lightTextTertiary;
  static Color get textDim => textTertiary;
  static Color get accent => isDark ? white : black;
  static Color get accentRed => white;
  static Color get accentGreen => white;
  static Color get accentGreenBg => isDark ? darkCard : lightCard;
  static Color get accentOrange => white;
  static Color get accentPurple => white;
  static Color get accentRedBg => isDark ? darkCard : lightCard;
  static Color get bgCard => card;
  static Color get bgInput => bg;

  static String get logoAsset => isDark ? 'assets/black-logo.png' : 'assets/logo.png';

  static Color metricColor(double v) => accent;

  static BoxDecoration cardDecoration({Color? bgColor}) => BoxDecoration(
    color: bgColor ?? card,
    borderRadius: BorderRadius.circular(8),
    border: Border.all(color: border),
  );

  static ThemeData get lightTheme => ThemeData(
    brightness: Brightness.light,
    scaffoldBackgroundColor: _lightWhite,
    colorScheme: ColorScheme.light(
      surface: _lightWhite,
      primary: _lightBlack,
      secondary: lightTextSecondary,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: _lightWhite,
      foregroundColor: _lightBlack,
      elevation: 0,
      scrolledUnderElevation: 1,
    ),
    dividerColor: lightBorder,
  );

  static ThemeData get darkTheme => ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: darkBg,
    colorScheme: ColorScheme.dark(
      surface: _darkWhite,
      primary: _darkBlack,
      secondary: darkTextSecondary,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: _darkWhite,
      foregroundColor: _darkBlack,
      elevation: 0,
      scrolledUnderElevation: 1,
    ),
    dividerColor: darkBorder,
  );

  static ThemeData get theme => isDark ? darkTheme : lightTheme;
}
