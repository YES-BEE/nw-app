import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

abstract final class AppColors {
  static const primary = Color(0xFF0957F7);
  static const cardSurface = paper;
  static const styleCardSurface = paper;
  static const styleCardBorder = Color(0xFF496D9E);
  static const styleCardLabel = Color(0xFFB5C7E6);
  static const styleCardAccent = Color(0xFF8DB9FF);
  static const primaryDark = Color(0xFF0045D4);
  static const textPrimary = Color(0xFF091832);
  static const textSecondary = Color(0xFF65718A);
  static const background = Color(0xFF00102D);
  static const secondaryActionBackground = Color(0xFF081B38);
  static const styleIcon = Color(0xFF7C3AED);
  static const styleIconSurface = Color(0xFFF3EEFF);
  static const plannedLotsIcon = Color(0xFF0F766E);
  static const quantityIcon = Color(0xFFB45309);
  static const dispatchBackground = Color(0xFF15803D);
  static const dispatchForeground = paper;
  static const dispatchBorder = Color(0xFF166534);
  static const pauseBackground = Color(0xFFF59E0B);
  static const pauseForeground = Color(0xFF451A03);
  static const paper = Color(0xFFFFFFFF);
  static const inputBorder = Color(0xFFD9DFE9);
  static const tableHeader = Color(0xFFF7F9FC);
  static const configurationBackground = Color(0xFFF5F7FB);
  static const configurationText = Color(0xFF17243B);
  static const configurationSecondary = Color(0xFF697B96);
  static const configurationDivider = Color(0xFFE1E7F0);
}

abstract final class AppTheme {
  static const listItemGap = 24.0;
  static const listHorizontalPadding = 16.0;
  static const listBottomSpacing = 16.0;
  static const cardRadius = BorderRadius.all(Radius.circular(6));
  static const radius = BorderRadius.all(Radius.circular(12));

  static ThemeData get standard => _build(configuration: false);
  static ThemeData get configuration => _build(configuration: true);

  static ButtonStyle get navyButtonStyle => FilledButton.styleFrom(
    minimumSize: const Size(56, 56),
    backgroundColor: AppColors.secondaryActionBackground,
    foregroundColor: AppColors.paper,
    disabledBackgroundColor: AppColors.secondaryActionBackground,
    disabledForegroundColor: AppColors.styleCardLabel,
    side: const BorderSide(color: AppColors.styleCardBorder),
  );

  static ButtonStyle get dispatchButtonStyle => navyButtonStyle.copyWith(
    backgroundColor: const WidgetStatePropertyAll(AppColors.dispatchBackground),
    foregroundColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? AppColors.dispatchForeground.withValues(alpha: 0.6)
          : AppColors.dispatchForeground,
    ),
    side: const WidgetStatePropertyAll(
      BorderSide(color: AppColors.dispatchBorder),
    ),
  );

  static ButtonStyle get pauseButtonStyle => navyButtonStyle.copyWith(
    backgroundColor: const WidgetStatePropertyAll(AppColors.pauseBackground),
    foregroundColor: const WidgetStatePropertyAll(AppColors.pauseForeground),
    side: const WidgetStatePropertyAll(BorderSide.none),
  );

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
    final materialText = ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
    ).textTheme.apply(bodyColor: text, displayColor: text);
    final textTheme = materialText.copyWith(
      bodySmall: materialText.bodySmall?.copyWith(color: secondary),
    );
    final buttonStyle = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(56, 56)),
      shape: WidgetStatePropertyAll(shape),
      textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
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
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: configuration ? text : AppColors.paper,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.cardSurface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(borderRadius: cardRadius),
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
        constraints: const BoxConstraints(minHeight: 56),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        labelStyle: textTheme.bodyLarge,
        hintStyle: textTheme.bodyLarge?.copyWith(color: secondary),
        helperStyle: textTheme.bodySmall,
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
