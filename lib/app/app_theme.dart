import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

abstract final class AppColors {
  static const primary = Color(0xFF0957F7);
  static const primaryDark = Color(0xFF0045D4);
  static const textPrimary = Color(0xFF091832);
  static const textSecondary = Color(0xFF65718A);
  static const background = Color(0xFF00102D);
  static const paper = Color(0xFFFFFFFF);
  static const inputBorder = Color(0xFFD9DFE9);
  static const tableHeader = Color(0xFFF7F9FC);
  static const configurationBackground = Color(0xFFF5F7FB);
  static const configurationText = Color(0xFF17243B);
  static const configurationSecondary = Color(0xFF697B96);
  static const configurationDivider = Color(0xFFE1E7F0);
}

abstract final class AppTheme {
  static const radius = BorderRadius.all(Radius.circular(5));

  static ThemeData get standard => _build(configuration: false);
  static ThemeData get configuration => _build(configuration: true);

  static ThemeData _build({required bool configuration}) {
    final text = configuration
        ? AppColors.configurationText
        : AppColors.textPrimary;
    final secondary = configuration
        ? AppColors.configurationSecondary
        : AppColors.textSecondary;
    final divider = configuration
        ? AppColors.configurationDivider
        : AppColors.inputBorder;
    final shape = const RoundedRectangleBorder(borderRadius: radius);
    final textTheme = TextTheme(
      bodyLarge: TextStyle(fontSize: 13, color: text),
      bodyMedium: TextStyle(fontSize: 13, color: text),
      bodySmall: TextStyle(fontSize: 13, color: secondary),
      titleLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: text,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: text,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: text,
      ),
      headlineSmall: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: text,
      ),
      labelLarge: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      labelMedium: TextStyle(fontSize: 13, color: text),
      labelSmall: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.4,
        color: AppColors.configurationSecondary,
      ),
    );
    final buttonStyle = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(48, configuration ? 40 : 47)),
      shape: WidgetStatePropertyAll(shape),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(
          fontFamily: 'Inter',
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      elevation: const WidgetStatePropertyAll(0),
    );
    final primaryBackground = WidgetStateProperty.resolveWith<Color>((states) {
      if (states.contains(WidgetState.disabled)) return AppColors.inputBorder;
      if (states.contains(WidgetState.pressed) ||
          states.contains(WidgetState.hovered)) {
        return AppColors.primaryDark;
      }
      return AppColors.primary;
    });
    final primaryForeground = WidgetStateProperty.resolveWith<Color>(
      (states) =>
          states.contains(WidgetState.disabled) ? secondary : AppColors.paper,
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      colorScheme: ColorScheme.light(
        primary: AppColors.primary,
        onPrimary: AppColors.paper,
        primaryContainer: AppColors.primaryDark,
        onPrimaryContainer: AppColors.paper,
        secondary: AppColors.primary,
        onSecondary: AppColors.paper,
        surface: AppColors.paper,
        onSurface: text,
        onSurfaceVariant: secondary,
        outline: AppColors.inputBorder,
        outlineVariant: divider,
        surfaceContainerHighest: AppColors.tableHeader,
        error: const Color(0xFFD32F2F),
      ),
      scaffoldBackgroundColor: configuration
          ? AppColors.configurationBackground
          : AppColors.background,
      dividerColor: divider,
      textTheme: textTheme,
      appBarTheme: AppBarThemeData(
        backgroundColor: configuration ? AppColors.paper : AppColors.background,
        foregroundColor: configuration ? text : AppColors.paper,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: configuration
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        titleTextStyle: TextStyle(
          fontFamily: 'Inter',
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: configuration ? text : AppColors.paper,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.paper,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: shape,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: buttonStyle.copyWith(
          backgroundColor: primaryBackground,
          foregroundColor: primaryForeground,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: buttonStyle.copyWith(
          backgroundColor: primaryBackground,
          foregroundColor: primaryForeground,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(style: buttonStyle),
      textButtonTheme: TextButtonThemeData(style: buttonStyle),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: AppColors.paper,
        constraints: const BoxConstraints(minHeight: 47),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: text,
        ),
        hintStyle: TextStyle(fontSize: 13, color: secondary),
        helperStyle: TextStyle(fontSize: 13, color: secondary),
        border: const OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: AppColors.inputBorder),
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: AppColors.inputBorder),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: AppColors.primary, width: 2),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.paper,
        shape: shape,
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.paper,
        shape: shape,
        textStyle: textTheme.bodyMedium,
      ),
      dropdownMenuTheme: DropdownMenuThemeData(textStyle: textTheme.bodyMedium),
      chipTheme: ChipThemeData(shape: shape, labelStyle: textTheme.bodyMedium),
      dataTableTheme: DataTableThemeData(
        headingRowColor: const WidgetStatePropertyAll(AppColors.tableHeader),
        headingTextStyle: textTheme.labelSmall,
        dataTextStyle: textTheme.bodyMedium,
        dividerThickness: 1,
      ),
    );
  }
}
