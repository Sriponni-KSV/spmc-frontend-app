import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
export 'form_scroll_helper.dart';
export 'discard_dialog_helper.dart';

class AppTheme {
  // ── Colors ────────────────────────────────────────────────────────────────
  static const Color backgroundColor = Color(
    0xFFF1F7FB,
  ); // Subtle blue-tinted background
  static const Color primaryColor = Color(0xFF065D96); // Logo Blue
  static const Color primaryLight = Color(0xFFEAF2F7);
  static const Color secondaryColor = Color(0xFF79B649); // Logo Green
  static const Color logoRed = Color(0xFFE53E3E); // Logo Red
  static const Color cardColor = Colors.white;

  static const Color textPrimaryColor = Color(
    0xFF1A202C,
  ); // Darker for better contrast
  static const Color textSecondaryColor = Color(0xFF718096);
  static const Color textMutedColor = Color(0xFFA0AEC0);

  static const Color borderColor = Color(0xFFE2E8F0);
  static const Color iconColor = Color(0xFF94A3B8);

  static const Color successColor = Color(
    0xFF79B649,
  ); // Using Logo Green for success
  static const Color successBg = Color(0xFFF1F8EB);

  static const Color infoColor = Color(0xFF065D96); // Using Logo Blue for info
  static const Color infoBg = Color(0xFFEAF2F7);

  static const Color warningColor = Color(0xFFDD6B20);
  static const Color warningBg = Color(0xFFFFFAF0);

  static const Color dangerColor = Color(0xFFE53E3E);
  static const Color dangerBg = Color(0xFFFFF5F5);

  // Nurse specific color (purple)
  static const Color nurseColor = Color(0xFF6B46C1);

  // Dark theme colors
  static const Color darkBackgroundColor = Color(0xFF0F172A); // Slate 900
  static const Color darkCardColor = Color(0xFF1E293B); // Slate 800
  static const Color darkSurfaceColor = Color(0xFF1E293B);
  static const Color darkBorderColor = Color(0xFF334155); // Slate 700
  static const Color darkTextPrimaryColor = Color(0xFFF8FAFC); // Slate 50
  static const Color darkTextSecondaryColor = Color(0xFF94A3B8); // Slate 400
  static const Color darkInputFillColor = Color(0xFF1E293B);

  static bool isDark(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  static Color getBackgroundColor(BuildContext context) {
    return isDark(context) ? darkBackgroundColor : backgroundColor;
  }

  static Color getCardColor(BuildContext context) {
    return isDark(context) ? darkCardColor : cardColor;
  }

  static Color getBorderColor(BuildContext context) {
    return isDark(context) ? darkBorderColor : borderColor;
  }

  static Color getTextPrimaryColor(BuildContext context) {
    return isDark(context) ? darkTextPrimaryColor : textPrimaryColor;
  }

  static Color getTextSecondaryColor(BuildContext context) {
    return isDark(context) ? darkTextSecondaryColor : textSecondaryColor;
  }

  static Color getIconColor(BuildContext context) {
    return isDark(context) ? darkTextSecondaryColor : iconColor;
  }

  // Aliases for backward compatibility
  static const Color alertBgColor = dangerBg;
  static const Color alertTextColor = dangerColor;
  static const Color infoBgColor = infoBg;
  static const Color labelColor = textSecondaryColor;

  static Color getStatusBgColor(String status) {
    switch (status) {
      case 'Confirmed':
      case 'Scheduled':
      case 'In-Progress':
        return primaryLight;
      case 'Checked In':
      case 'Checked-in':
        return const Color(0xFFCCFBF1);
      case 'Waiting':
        return const Color(0xFFFEF3C7);
      case 'In Consultation':
        return const Color(0xFFEDE9FE);
      case 'Completed':
      case 'Verified':
        return const Color(0xFFDCFCE7);
      case 'No Show':
      case 'No-Show':
        return const Color(0xFFF3F4F6);
      case 'Cancelled':
        return const Color(0xFFFEE2E2);
      default:
        return const Color(0xFFF3F4F6);
    }
  }

  static Color getStatusTextColor(String status) {
    switch (status) {
      case 'Confirmed':
      case 'Scheduled':
      case 'In-Progress':
        return primaryColor;
      case 'Checked In':
      case 'Checked-in':
        return const Color(0xFF0F766E);
      case 'Waiting':
        return const Color(0xFF92400E);
      case 'In Consultation':
        return const Color(0xFF5B21B6);
      case 'Completed':
      case 'Verified':
        return const Color(0xFF166534);
      case 'No Show':
      case 'No-Show':
        return const Color(0xFF374151);
      case 'Cancelled':
        return const Color(0xFF991B1B);
      default:
        return const Color(0xFF374151);
    }
  }

  // ── Layout Constants ──────────────────────────────────────────────────────
  static const double borderRadius = 12.0;
  static const double paddingSmall = 8.0;
  static const double paddingMedium = 16.0;
  static const double paddingLarge = 24.0;
  static const double cardElevation =
      0.0; // Modern flat look with border/shadow

  static List<BoxShadow> get cardShadow => [
    BoxShadow(
      color: Colors.black.withOpacity(0.04),
      blurRadius: 16,
      offset: const Offset(0, 4),
    ),
  ];

  static const String fontFamily = 'Inter';

  // ── Typography ────────────────────────────────────────────────────────────-
  static TextTheme get textTheme => const TextTheme(
    displayLarge: TextStyle(
      fontFamily: fontFamily,
      fontSize: 26,
      fontWeight: FontWeight.bold,
      color: textPrimaryColor,
      letterSpacing: -0.4,
    ),
    headlineMedium: TextStyle(
      fontFamily: fontFamily,
      fontSize: 22,
      fontWeight: FontWeight.w600,
      color: textPrimaryColor,
    ),
    titleMedium: TextStyle(
      fontFamily: fontFamily,
      fontSize: 18,
      fontWeight: FontWeight.w500,
      color: textPrimaryColor,
    ),
    bodyLarge: TextStyle(
      fontFamily: fontFamily,
      fontSize: 16,
      fontWeight: FontWeight.normal,
      color: textPrimaryColor,
    ),
    bodyMedium: TextStyle(
      fontFamily: fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.normal,
      color: textPrimaryColor,
    ),
    bodySmall: TextStyle(
      fontFamily: fontFamily,
      fontSize: 12,
      fontWeight: FontWeight.normal,
      color: textSecondaryColor,
    ),
    labelLarge: TextStyle(
      fontFamily: fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: textPrimaryColor,
    ),
  );

  /// Standardized Page Title typography style across the entire HMS application.
  static TextStyle pageTitleStyle(BuildContext context, {bool isMobile = false}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: isMobile ? 22 : 26,
      fontWeight: FontWeight.bold,
      color: getTextPrimaryColor(context),
      letterSpacing: -0.4,
    );
  }

  /// Standardized Page Subtitle typography style across the entire HMS application.
  static TextStyle pageSubtitleStyle(BuildContext context, {bool isMobile = false}) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: isMobile ? 12.5 : 13.5,
      fontWeight: FontWeight.w400,
      color: getTextSecondaryColor(context),
      height: 1.3,
    );
  }

  // ── Button Styles ─────────────────────────────────────────────────────────
  static ButtonStyle baseButtonStyle({
    required Color backgroundColor,
    required Color foregroundColor,
    double? elevation,
  }) {
    return ElevatedButton.styleFrom(
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      elevation: elevation ?? 0,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      textStyle: const TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  static ButtonStyle get primaryButton => baseButtonStyle(
    backgroundColor: primaryColor,
    foregroundColor: Colors.white,
  );

  static ButtonStyle get secondaryButton => baseButtonStyle(
    backgroundColor: secondaryColor,
    foregroundColor: Colors.white,
  );

  static ButtonStyle get logoRedButton =>
      baseButtonStyle(backgroundColor: logoRed, foregroundColor: Colors.white);

  static ButtonStyle get successButton => baseButtonStyle(
    backgroundColor: successColor,
    foregroundColor: Colors.white,
  );

  static ButtonStyle get dangerButton => baseButtonStyle(
    backgroundColor: dangerColor,
    foregroundColor: Colors.white,
  );

  static ButtonStyle get warningButton => baseButtonStyle(
    backgroundColor: warningColor,
    foregroundColor: Colors.white,
  );

  static ButtonStyle get outlinedButton => OutlinedButton.styleFrom(
    foregroundColor: primaryColor,
    side: const BorderSide(color: borderColor),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(borderRadius),
    ),
    textStyle: const TextStyle(
      fontFamily: fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
  );

  static ButtonStyle get cancelButton => OutlinedButton.styleFrom(
    foregroundColor: textSecondaryColor,
    side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.2),
    backgroundColor: Colors.transparent,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(borderRadius),
    ),
    textStyle: const TextStyle(
      fontFamily: fontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
  );

  /// Renders a form field label where any `*` is always styled in red.
  static Widget requiredLabel(String text, {TextStyle? style}) {
    final trimmed = text.trimRight();
    if (!trimmed.contains('*')) {
      return Text(text, style: style);
    }
    final spans = <InlineSpan>[];
    final parts = text.split('*');
    for (int i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) {
        spans.add(TextSpan(text: parts[i], style: style));
      }
      if (i < parts.length - 1) {
        spans.add(
          TextSpan(
            text: '*',
            style: (style ?? const TextStyle()).copyWith(
              color: Colors.red,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      }
    }
    return Text.rich(TextSpan(children: spans));
  }

  // ── Input Decoration ──────────────────────────────────────────────────────
  static InputDecoration standardInputDecoration({
    BuildContext? context,
    String? label,
    IconData? prefixIcon,
    Widget? suffixIcon,
    String? hintText,
  }) {
    final dark = context != null && isDark(context);
    final labelTxtStyle = TextStyle(
      color: dark ? darkTextSecondaryColor : textSecondaryColor,
      fontSize: 14,
    );
    return InputDecoration(
      label: label != null ? requiredLabel(label, style: labelTxtStyle) : null,
      hintText: hintText,
      prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 20) : null,
      suffixIcon: suffixIcon,
      counterText: '',
      filled: true,
      fillColor: dark ? darkInputFillColor : const Color(0xFFF1F5F9),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      labelStyle: labelTxtStyle,
      hintStyle: TextStyle(
        color: dark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
        fontSize: 14,
      ),
      errorMaxLines: 2,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: dark ? const BorderSide(color: darkBorderColor) : BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: dark ? const BorderSide(color: darkBorderColor) : BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: primaryColor, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: dangerColor, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: dangerColor, width: 1.5),
      ),
    );
  }


  // ── Card Decoration ───────────────────────────────────────────────────────
  static BoxDecoration cardDecoration = BoxDecoration(
    color: cardColor,
    borderRadius: BorderRadius.circular(borderRadius),
    boxShadow: cardShadow,
    border: Border.all(color: borderColor.withOpacity(0.5)),
  );

  static BoxDecoration getCardDecoration(BuildContext context) {
    final dark = isDark(context);
    return BoxDecoration(
      color: dark ? darkCardColor : cardColor,
      borderRadius: BorderRadius.circular(borderRadius),
      boxShadow: dark ? [] : cardShadow,
      border: Border.all(
        color: dark ? darkBorderColor : borderColor.withOpacity(0.5),
      ),
    );
  }

  static ButtonStyle getCancelButton(BuildContext context) {
    final dark = isDark(context);
    return OutlinedButton.styleFrom(
      foregroundColor: dark ? darkTextSecondaryColor : textSecondaryColor,
      side: BorderSide(
        color: dark ? darkBorderColor : const Color(0xFFCBD5E1),
        width: 1.2,
      ),
      backgroundColor: Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      textStyle: const TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  static ButtonStyle getOutlinedButton(BuildContext context) {
    final dark = isDark(context);
    return OutlinedButton.styleFrom(
      foregroundColor: dark ? const Color(0xFF60A5FA) : primaryColor,
      side: BorderSide(color: dark ? darkBorderColor : borderColor),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      textStyle: const TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  // ── Table Heading & Header Common Styles ──────────────────────────────────
  static Color getTableHeadingRowColor(BuildContext context) {
    return isDark(context) ? darkSurfaceColor : const Color(0xFFEDF2F7);
  }

  static Color getTableHeadingTextColor(BuildContext context) {
    return isDark(context) ? darkTextSecondaryColor : const Color(0xFF475569);
  }

  static Color getTableHeadingIconColor(BuildContext context) {
    return isDark(context) ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
  }

  static const double tableHeadingIconSize = 14.0;

  static TextStyle tableHeadingTextStyle(
    BuildContext context, {
    TextAlign textAlign = TextAlign.start,
    double fontSize = 12.0,
    FontWeight fontWeight = FontWeight.w600,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: getTableHeadingTextColor(context),
      letterSpacing: 0.5,
    );
  }

  static BoxDecoration tableHeaderDecoration(
    BuildContext context, {
    double borderRadius = 12.0,
    bool showBottomBorder = true,
  }) {
    final dark = isDark(context);
    return BoxDecoration(
      color: getTableHeadingRowColor(context),
      borderRadius: BorderRadius.only(
        topLeft: Radius.circular(borderRadius),
        topRight: Radius.circular(borderRadius),
      ),
      border: showBottomBorder
          ? Border(
              bottom: BorderSide(color: getBorderColor(context)),
            )
          : null,
    );
  }

  static Widget tableHeaderCell({
    required BuildContext context,
    required String label,
    IconData? icon,
    int flex = 1,
    TextAlign textAlign = TextAlign.start,
    EdgeInsetsGeometry? padding,
    MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start,
  }) {
    final textWidget = Text(
      label,
      textAlign: textAlign,
      style: tableHeadingTextStyle(context, textAlign: textAlign),
      overflow: TextOverflow.ellipsis,
    );

    Widget content;
    if (icon != null) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: mainAxisAlignment,
        children: [
          Icon(
            icon,
            size: tableHeadingIconSize,
            color: getTableHeadingIconColor(context),
          ),
          const SizedBox(width: 6),
          Flexible(child: textWidget),
        ],
      );
    } else {
      content = textWidget;
    }

    if (padding != null) {
      content = Padding(padding: padding, child: content);
    }

    return flex > 0 ? Expanded(flex: flex, child: content) : content;
  }

  static Widget tableRowHeaderCell({
    required BuildContext context,
    required String label,
    IconData? icon,
    TextAlign textAlign = TextAlign.start,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
    MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start,
  }) {
    return tableHeaderCell(
      context: context,
      label: label,
      icon: icon,
      flex: 0,
      textAlign: textAlign,
      padding: padding,
      mainAxisAlignment: mainAxisAlignment,
    );
  }

  static DataColumn dataColumnHeader({
    required BuildContext context,
    required String label,
    IconData? icon,
    TextAlign textAlign = TextAlign.start,
  }) {
    final textWidget = Text(
      label,
      textAlign: textAlign,
      style: tableHeadingTextStyle(context, textAlign: textAlign),
    );

    Widget labelWidget;
    if (icon != null) {
      labelWidget = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: tableHeadingIconSize,
            color: getTableHeadingIconColor(context),
          ),
          const SizedBox(width: 6),
          textWidget,
        ],
      );
    } else {
      labelWidget = textWidget;
    }

    return DataColumn(label: labelWidget);
  }

  // ── Theme Data ────────────────────────────────────────────────────────────
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      primaryColor: primaryColor,
      scaffoldBackgroundColor: backgroundColor,
      fontFamily: fontFamily,
      textTheme: GoogleFonts.interTextTheme(textTheme),
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        primary: primaryColor,
        secondary: secondaryColor,
        surface: cardColor,
        background: backgroundColor,
        error: dangerColor,
      ),

      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: textPrimaryColor,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.headlineMedium?.copyWith(fontSize: 18),
        iconTheme: const IconThemeData(color: primaryColor),
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),

      cardTheme: CardThemeData(
        color: cardColor,
        elevation: cardElevation,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          side: const BorderSide(color: borderColor),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(style: primaryButton),
      outlinedButtonTheme: OutlinedButtonThemeData(style: outlinedButton),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: primaryColor, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: dangerColor, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: dangerColor, width: 1.5),
        ),
        labelStyle: const TextStyle(color: textSecondaryColor, fontSize: 14),
        hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 14),
      ),

      dividerTheme: const DividerThemeData(
        color: borderColor,
        thickness: 1,
        space: 1,
      ),

      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStateProperty.resolveWith(
          (states) => const Color(0xFFEDF2F7),
        ),
        headingTextStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 12.0,
          fontWeight: FontWeight.w600,
          color: Color(0xFF475569),
          letterSpacing: 0.5,
        ),
        headingRowHeight: 52,
        dataTextStyle: textTheme.bodyMedium,
        dividerThickness: 1,
        horizontalMargin: paddingMedium,
      ),
    );
  }

  static ThemeData get darkTheme {
    const darkText = TextTheme(
      displayLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 28,
        fontWeight: FontWeight.bold,
        color: darkTextPrimaryColor,
        letterSpacing: -0.5,
      ),
      headlineMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: darkTextPrimaryColor,
      ),
      titleMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w500,
        color: darkTextPrimaryColor,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 16,
        fontWeight: FontWeight.normal,
        color: darkTextPrimaryColor,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.normal,
        color: darkTextPrimaryColor,
      ),
      bodySmall: TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.normal,
        color: darkTextSecondaryColor,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: darkTextPrimaryColor,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      primaryColor: primaryColor,
      scaffoldBackgroundColor: darkBackgroundColor,
      canvasColor: darkBackgroundColor,
      cardColor: darkCardColor,
      fontFamily: fontFamily,
      textTheme: GoogleFonts.interTextTheme(darkText),
      colorScheme: const ColorScheme.dark(
        primary: primaryColor,
        secondary: secondaryColor,
        surface: darkCardColor,
        error: dangerColor,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: darkTextPrimaryColor,
        onError: Colors.white,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkCardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: darkBorderColor),
        ),
      ),
      drawerTheme: const DrawerThemeData(
        backgroundColor: darkCardColor,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: darkCardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: darkBorderColor),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: darkCardColor,
        foregroundColor: darkTextPrimaryColor,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: darkText.headlineMedium?.copyWith(fontSize: 18),
        iconTheme: const IconThemeData(color: Colors.white),
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      cardTheme: CardThemeData(
        color: darkCardColor,
        elevation: cardElevation,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          side: const BorderSide(color: darkBorderColor),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(style: primaryButton),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: darkTextPrimaryColor,
          side: const BorderSide(color: darkBorderColor),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkInputFillColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: darkBorderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: darkBorderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: primaryColor, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: dangerColor, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: dangerColor, width: 1.5),
        ),
        labelStyle: const TextStyle(color: darkTextSecondaryColor, fontSize: 14),
        hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 14),
      ),
      dividerTheme: const DividerThemeData(
        color: darkBorderColor,
        thickness: 1,
        space: 1,
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStateProperty.resolveWith(
          (states) => darkSurfaceColor,
        ),
        headingTextStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 12.0,
          fontWeight: FontWeight.w600,
          color: darkTextSecondaryColor,
          letterSpacing: 0.5,
        ),
        headingRowHeight: 52,
        dataTextStyle: darkText.bodyMedium,
        dividerThickness: 1,
        horizontalMargin: paddingMedium,
      ),
    );
  }

  // ── Avatar Colors ─────────────────────────────────────────────────────────
  static const List<Map<String, Color>> avatarColorPalettes = [
    {'bg': Color(0xFFEBF8FF), 'text': Color(0xFF2B6CB0)}, // Blue
    {'bg': Color(0xFFF0FFF4), 'text': Color(0xFF2F855A)}, // Green
    {'bg': Color(0xFFFFF5F5), 'text': Color(0xFFC53030)}, // Red
    {'bg': Color(0xFFFEFCBF), 'text': Color(0xFFB7791F)}, // Yellow
    {'bg': Color(0xFFFAF5FF), 'text': Color(0xFF6B46C1)}, // Purple
    {'bg': Color(0xFFE6FFFA), 'text': Color(0xFF2C7A7B)}, // Teal
    {'bg': Color(0xFFFFEFFF), 'text': Color(0xFFB83280)}, // Pink
    {'bg': Color(0xFFF7FAFC), 'text': Color(0xFF2D3748)}, // Gray
  ];

  static Map<String, Color> getAvatarColors(String name) {
    if (name.isEmpty) return avatarColorPalettes[0];
    int hash = 0;
    for (int i = 0; i < name.length; i++) {
      hash = name.codeUnitAt(i) + ((hash << 5) - hash);
    }
    final index = hash.abs() % avatarColorPalettes.length;
    return avatarColorPalettes[index];
  }
}
