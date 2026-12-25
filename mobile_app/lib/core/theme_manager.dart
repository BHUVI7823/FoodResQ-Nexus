import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppThemePreset {
  emeraldService,
  oceanBlue,
  royalPurple,
  warmOrange,
  custom,
}

/// Official FoodResQ Nexus public-service palette (Aadhaar-inspired simplicity).
class FoodResQColors {
  static const Color primaryEmerald = Color(0xFF07865C);
  static const Color deepGreen = Color(0xFF075B43);
  static const Color background = Color(0xFFF7F9F8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color softMint = Color(0xFFE5F5ED);
  static const Color primaryText = Color(0xFF202A26);
  static const Color secondaryText = Color(0xFF68756E);
  static const Color border = Color(0xFFE1E9E4);
  static const Color warning = Color(0xFFE9A23B);
  static const Color error = Color(0xFFD94848);
  static const Color success = Color(0xFF16865C);
}

class ThemeManager extends ChangeNotifier {
  static const _modeKey = 'theme_mode';
  static const _presetKey = 'theme_preset';
  static const _customColorKey = 'theme_custom_color';
  static const _highContrastKey = 'theme_high_contrast';

  ThemeMode _themeMode = ThemeMode.light;
  AppThemePreset _preset = AppThemePreset.emeraldService;
  Color _customColor = FoodResQColors.primaryEmerald;
  bool _highContrast = false;

  ThemeMode get themeMode => _themeMode;
  AppThemePreset get preset => _preset;
  Color get customColor => _customColor;
  bool get highContrast => _highContrast;

  static const Map<AppThemePreset, Color> presetColors = {
    AppThemePreset.emeraldService: FoodResQColors.primaryEmerald,
    AppThemePreset.oceanBlue: Color(0xFF0284C7),
    AppThemePreset.royalPurple: Color(0xFF6D28D9),
    AppThemePreset.warmOrange: Color(0xFFD97706),
  };

  static const List<Color> customSwatches = [
    FoodResQColors.primaryEmerald,
    FoodResQColors.deepGreen,
    Color(0xFF0284C7),
    Color(0xFF0D9488),
    Color(0xFF6D28D9),
    Color(0xFFD97706),
    Color(0xFFDC2626),
    Color(0xFF475569),
  ];

  static String labelForPreset(AppThemePreset preset) {
    switch (preset) {
      case AppThemePreset.emeraldService:
        return 'Emerald Green';
      case AppThemePreset.oceanBlue:
        return 'Ocean Blue';
      case AppThemePreset.royalPurple:
        return 'Royal Purple';
      case AppThemePreset.warmOrange:
        return 'Warm Amber';
      case AppThemePreset.custom:
        return 'Custom Accent';
    }
  }

  Color get activeSeedColor => _preset == AppThemePreset.custom
      ? _customColor
      : (presetColors[_preset] ?? FoodResQColors.primaryEmerald);

  Future<void> loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final modeIndex = prefs.getInt(_modeKey);
    if (modeIndex != null && modeIndex >= 0 && modeIndex < ThemeMode.values.length) {
      _themeMode = ThemeMode.values[modeIndex];
    }
    final presetName = prefs.getString(_presetKey);
    if (presetName != null) {
      _preset = AppThemePreset.values.firstWhere(
        (e) => e.name == presetName,
        orElse: () => AppThemePreset.emeraldService,
      );
    }
    final customVal = prefs.getInt(_customColorKey);
    if (customVal != null) {
      _customColor = Color(customVal);
    }
    _highContrast = prefs.getBool(_highContrastKey) ?? false;
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_modeKey, mode.index);
    notifyListeners();
  }

  Future<void> setPreset(AppThemePreset preset) async {
    _preset = preset;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_presetKey, preset.name);
    notifyListeners();
  }

  Future<void> setCustomColor(Color color) async {
    _customColor = color;
    _preset = AppThemePreset.custom;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_customColorKey, color.toARGB32());
    await prefs.setString(_presetKey, AppThemePreset.custom.name);
    notifyListeners();
  }

  Future<void> setHighContrast(bool enabled) async {
    _highContrast = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_highContrastKey, enabled);
    notifyListeners();
  }

  ThemeData buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final primary = activeSeedColor;

    var scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      primary: primary,
      secondary: isDark ? const Color(0xFF34D399) : FoodResQColors.deepGreen,
      tertiary: FoodResQColors.warning,
      error: FoodResQColors.error,
    );

    if (isDark) {
      scheme = scheme.copyWith(
        surface: _highContrast ? Colors.black : const Color(0xFF141B18),
        surfaceContainerLowest: const Color(0xFF0E1412),
        surfaceContainerLow: const Color(0xFF141B18),
        surfaceContainer: const Color(0xFF1C2622),
        surfaceContainerHigh: const Color(0xFF24302B),
        surfaceContainerHighest: const Color(0xFF2D3B35),
        onSurface: Colors.white,
        onSurfaceVariant: const Color(0xFFB7C4BE),
        outline: _highContrast ? Colors.white : const Color(0xFF36453F),
        outlineVariant: const Color(0xFF2B3833),
        onPrimary: Colors.white,
      );
    } else {
      scheme = scheme.copyWith(
        surface: FoodResQColors.surface,
        surfaceContainerLowest: FoodResQColors.surface,
        surfaceContainerLow: FoodResQColors.background,
        surfaceContainer: FoodResQColors.surface,
        surfaceContainerHigh: FoodResQColors.softMint,
        surfaceContainerHighest: const Color(0xFFD7EAE0),
        onSurface: _highContrast ? Colors.black : FoodResQColors.primaryText,
        onSurfaceVariant: _highContrast ? Colors.black87 : FoodResQColors.secondaryText,
        outline: _highContrast ? Colors.black : FoodResQColors.border,
        outlineVariant: FoodResQColors.border,
        onPrimary: Colors.white,
        primaryContainer: FoodResQColors.softMint,
        onPrimaryContainer: FoodResQColors.deepGreen,
      );
    }

    final scaffoldBg = _highContrast
        ? (isDark ? Colors.black : Colors.white)
        : (isDark ? const Color(0xFF0E1412) : FoodResQColors.background);

    final cardBg = _highContrast
        ? (isDark ? const Color(0xFF111815) : Colors.white)
        : (isDark ? const Color(0xFF1C2622) : FoodResQColors.surface);

    final borderCol = _highContrast
        ? scheme.outline
        : (isDark ? const Color(0xFF31403A) : FoodResQColors.border);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      dividerColor: borderCol,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? const Color(0xFF141B18) : FoodResQColors.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: scheme.onSurface,
        ),
        shape: Border(bottom: BorderSide(color: borderCol, width: 1)),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderCol, width: _highContrast ? 1.5 : 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(120, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          elevation: 0,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(120, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: isDark ? Colors.white : FoodResQColors.deepGreen,
          minimumSize: const Size(120, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          side: BorderSide(color: isDark ? borderCol : primary.withValues(alpha: 0.45), width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF141B18) : FoodResQColors.surface,
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant.withValues(alpha: 0.75)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderCol),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderCol),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? const Color(0xFF141B18) : FoodResQColors.surface,
        indicatorColor: isDark ? primary.withValues(alpha: 0.25) : FoodResQColors.softMint,
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF24302B) : FoodResQColors.primaryText,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderCol),
        ),
      ),
    );
  }
}
