import 'package:flutter/material.dart';

abstract final class LudivexTheme {
  static const accent = Color(0xFFBCACFF);

  static ThemeData build(
    Brightness brightness, {
    bool oled = false,
    Color? accentColor,
  }) {
    final dark = brightness == Brightness.dark;
    final isOled = dark && oled;
    var colors = ColorScheme.fromSeed(
      seedColor: const Color(0xFF7957DC),
      brightness: brightness,
      primary: dark ? const Color(0xFFA78BFA) : const Color(0xFF6D28D9),
      secondary: dark ? const Color(0xFF00E5FF) : const Color(0xFF0284C7),
      onSecondary: dark ? const Color(0xFF021B24) : Colors.white,
      onPrimary: dark ? const Color(0xFF1E1035) : Colors.white,
      surface: isOled
          ? const Color(0xFF000000)
          : (dark ? const Color(0xFF10131E) : Colors.white),
      onSurface: dark ? const Color(0xFFF3F4F8) : const Color(0xFF191B20),
      onSurfaceVariant: dark
          ? const Color(0xFF9EA3B5)
          : const Color(0xFF565B67),
      outlineVariant: isOled
          ? const Color(0xFF1E2433)
          : (dark ? const Color(0xFF262D3E) : const Color(0xFFDCE0E7)),
      primaryContainer: dark
          ? (isOled ? const Color(0xFF261842) : const Color(0xFF2E1F52))
          : const Color(0xFFEDE4FF),
      onPrimaryContainer: dark
          ? const Color(0xFFE9DEFF)
          : const Color(0xFF301F59),
      secondaryContainer: dark
          ? (isOled ? const Color(0xFF07232E) : const Color(0xFF0F3242))
          : const Color(0xFFDCEFFF),
      onSecondaryContainer: dark
          ? const Color(0xFFB8EEFF)
          : const Color(0xFF10334C),
      surfaceContainerHighest: isOled
          ? const Color(0xFF10141D)
          : (dark ? const Color(0xFF222938) : const Color(0xFFEAEDF2)),
      surfaceContainerLow: isOled
          ? const Color(0xFF07090F)
          : (dark ? const Color(0xFF0C0E16) : const Color(0xFFF5F6F8)),
      surfaceContainer: isOled
          ? const Color(0xFF0A0C14)
          : (dark ? const Color(0xFF131723) : const Color(0xFFF0F2F5)),
      surfaceContainerHigh: isOled
          ? const Color(0xFF0E1119)
          : (dark ? const Color(0xFF181D2A) : const Color(0xFFEDEFF3)),
    );
    if (accentColor != null) {
      final palette = ColorScheme.fromSeed(
        seedColor: accentColor,
        brightness: brightness,
      );
      colors = colors.copyWith(
        primary: palette.primary,
        onPrimary: palette.onPrimary,
        primaryContainer: palette.primaryContainer,
        onPrimaryContainer: palette.onPrimaryContainer,
        secondary: palette.secondary,
        onSecondary: palette.onSecondary,
        secondaryContainer: palette.secondaryContainer,
        onSecondaryContainer: palette.onSecondaryContainer,
      );
    }
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colors,
    );
    return base.copyWith(
      splashFactory: InkRipple.splashFactory,
      hoverColor: colors.primary.withValues(alpha: .06),
      scaffoldBackgroundColor: isOled
          ? const Color(0xFF000000)
          : (dark ? const Color(0xFF0A0C13) : const Color(0xFFF7F8FC)),
      textTheme: base.textTheme
          .apply(bodyColor: colors.onSurface, displayColor: colors.onSurface)
          .copyWith(
            headlineLarge: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.1,
              color: colors.onSurface,
            ),
            headlineMedium: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.8,
              color: colors.onSurface,
            ),
            titleLarge: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: colors.onSurface,
            ),
            bodyMedium: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              letterSpacing: -0.15,
              color: colors.onSurface,
            ),
            bodySmall: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: colors.onSurfaceVariant,
            ),
          ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: colors.onSurfaceVariant),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: colors.primary),
      dividerColor: colors.outlineVariant.withValues(alpha: .55),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: isOled ? const Color(0xFF000000) : Colors.transparent,
        foregroundColor: colors.onSurface,
        titleTextStyle: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: colors.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        color: isOled ? const Color(0xFF07090C) : colors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isOled
                ? const Color(0xFF1E2433)
                : (dark ? const Color(0xFF222938) : colors.outlineVariant.withValues(alpha: .32)),
            width: 1,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        helperMaxLines: 3,
        errorMaxLines: 3,
        filled: true,
        fillColor: isOled
            ? const Color(0xFF07090C)
            : (dark ? const Color(0xFF10131E) : colors.surfaceContainerLow),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        hintStyle: TextStyle(
          fontFamily: 'Roboto',
          color: colors.onSurfaceVariant.withValues(alpha: 0.7),
          fontSize: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: dark ? const Color(0xFF222938) : colors.outlineVariant,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: dark ? const Color(0xFF1E2433) : colors.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: colors.primary,
            width: 1.5,
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        side: BorderSide(
          color: dark ? const Color(0xFF222938) : colors.outlineVariant.withValues(alpha: .5),
          width: 0.9,
        ),
        backgroundColor: isOled
            ? const Color(0xFF0E1115)
            : (dark ? const Color(0xFF121622) : colors.surfaceContainerLow),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        selectedColor: colors.primary.withValues(alpha: .22),
        labelStyle: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: colors.onSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: isOled ? const Color(0xFF000000) : colors.surface,
        elevation: 0,
        indicatorColor: colors.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Roboto',
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? colors.primary
                : colors.onSurfaceVariant,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          side: BorderSide(
            color: isOled ? const Color(0xFF22262E) : colors.outlineVariant,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isOled
            ? const Color(0xFF0A0C0F)
            : colors.surfaceContainerLow,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: isOled
                ? const Color(0xFF22262E)
                : colors.outlineVariant.withValues(alpha: .7),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: isOled ? const Color(0xFF0E1115) : colors.surfaceContainerLow,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 450),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colors.inverseSurface,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: TextStyle(color: colors.onInverseSurface, fontSize: 12),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colors.onSurfaceVariant,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isOled ? const Color(0xFF07090C) : colors.surface,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
    );
  }
}
