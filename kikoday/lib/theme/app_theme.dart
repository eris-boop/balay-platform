import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Airy crisp pearl-white surfaces inspired by the new collage (Minji / Meeet / Omo)
  static const Color canvas = Color(0xFFFFFFFF);
  static const Color pearl = Color(0xFFF6F7FB);
  static const Color cream = Color(0xFFF6F7FB); // unified clean pearl canvas across app
  static const Color softGray = Color(0xFFF1F2F7);
  static const Color softGrayAlt = Color(0xFFE9ECF4);
  static const Color ink = Color(0xFF14151C);
  static const Color inkMuted = Color(0xFF6E7282);
  static const Color inkLight = Color(0xFFA0A5B5);
  static const Color divider = Color(0xFFEAECF3);

  // Signature joyful accents (matching the collage + both videos!)
  static const Color purple = Color(0xFF6C5CE7);
  static const Color purpleDark = Color(0xFF5342D0);
  static const Color purpleSoft = Color(0xFFF0EDFF);

  static const Color orange = Color(0xFFFF9F1C);
  static const Color orangeSoft = Color(0xFFFFF1DC);
  static const Color amber = Color(0xFFFFC107);
  static const Color amberSoft = Color(0xFFFFF5CC);
  static const Color amberDeep = Color(0xFF7A5200);

  static const Color mint = Color(0xFF78E2BA);
  static const Color mintSoft = Color(0xFFE4FBF1);
  static const Color mintDeep = Color(0xFF127A54);

  static const Color sky = Color(0xFF8FD6FA);
  static const Color skySoft = Color(0xFFE8F6FF);
  static const Color skyDeep = Color(0xFF15698C);

  static const Color lime = Color(0xFFD9EE7C);
  static const Color limeDeep = Color(0xFF536909);

  static const Color pink = Color(0xFFF8A8DC);
  static const Color pinkHot = Color(0xFFFF5BB0);
  static const Color pinkSoft = Color(0xFFFFEDF6);
  static const Color pinkDeep = Color(0xFF911F61);

  static const Color greenBean = Color(0xFF74B743);
  static const Color greenBeanSoft = Color(0xFFE7F5D8);
  static const Color greenBeanDeep = Color(0xFF335B13);

  // Chat surfaces
  static const Color chatBg = Color(0xFFF4F5FA);
  static const Color bubbleMe = Color(0xFF6C5CE7);
  static const Color bubbleOther = Color(0xFFFFFFFF);
  static const Color bubbleBot = Color(0xFFF2EEFF);
  static const Color waGreen = Color(0xFF25D366);
  static const Color online = Color(0xFF22C55E);
  static const Color danger = Color(0xFFE5484D);

  // Collage signature gradients
  static const LinearGradient sunriseGrad = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFDFF2FF), Color(0xFFF4EEFF), Color(0xFFFFF3DC)],
  );

  static const LinearGradient heroVioletGrad = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF8F7BFF), Color(0xFF6C5CE7), Color(0xFFE97BC8)],
  );

  static const LinearGradient warmActionGrad = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFFFF9636), Color(0xFFF472B6)],
  );

  static const LinearGradient cardPinkGrad = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFD5AD2), Color(0xFFA77BFF)],
  );
}

class AppText {
  AppText._();

  static const String displayFont = 'ArchivoBlack';
  static const String brandFont = 'Fredoka';
  static const String bodyFont = 'PlusJakartaSans';

  static TextStyle brand({
    double size = 28,
    Color color = AppColors.canvas,
    double letterSpacing = -0.6,
  }) =>
      TextStyle(
        fontFamily: brandFont,
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color,
        letterSpacing: letterSpacing,
        height: 1.04,
      );

  static TextStyle display({
    double size = 25,
    Color color = AppColors.ink,
    double height = 1.04,
    double letterSpacing = -0.5,
  }) =>
      TextStyle(
        fontFamily: displayFont,
        fontSize: size,
        fontWeight: FontWeight.w400,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );

  static TextStyle stat({
    double size = 28,
    Color color = AppColors.ink,
  }) =>
      TextStyle(
        fontFamily: bodyFont,
        fontSize: size,
        fontWeight: FontWeight.w800,
        color: color,
        letterSpacing: -0.9,
        height: 1.05,
      );

  static TextStyle h2({
    double size = 18,
    Color color = AppColors.ink,
  }) =>
      TextStyle(
        fontFamily: bodyFont,
        fontSize: size,
        fontWeight: FontWeight.w800,
        color: color,
        letterSpacing: -0.35,
        height: 1.16,
      );

  static TextStyle body({
    double size = 14,
    FontWeight weight = FontWeight.w500,
    Color color = AppColors.ink,
    double height = 1.4,
  }) =>
      TextStyle(
        fontFamily: bodyFont,
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
      );

  static TextStyle label({
    double size = 12,
    FontWeight weight = FontWeight.w700,
    Color color = AppColors.inkMuted,
  }) =>
      TextStyle(
        fontFamily: bodyFont,
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: 0.05,
      );
}

class AppShadows {
  AppShadows._();

  static List<BoxShadow> softCard = [
    BoxShadow(
      color: const Color(0xFF1E2235).withValues(alpha: 0.055),
      blurRadius: 20,
      offset: const Offset(0, 6),
    ),
    BoxShadow(
      color: const Color(0xFF1E2235).withValues(alpha: 0.025),
      blurRadius: 4,
      offset: const Offset(0, 1),
    ),
  ];

  static List<BoxShadow> floatingNav = [
    BoxShadow(
      color: const Color(0xFF1A1D2E).withValues(alpha: 0.11),
      blurRadius: 30,
      offset: const Offset(0, 10),
    ),
    BoxShadow(
      color: const Color(0xFF1A1D2E).withValues(alpha: 0.04),
      blurRadius: 6,
      offset: const Offset(0, 2),
    ),
  ];

  static List<BoxShadow> fab = [
    BoxShadow(
      color: AppColors.purple.withValues(alpha: 0.34),
      blurRadius: 22,
      offset: const Offset(0, 8),
    ),
  ];
}

ThemeData buildAppTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    fontFamily: AppText.bodyFont,
    scaffoldBackgroundColor: AppColors.pearl,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.purple,
      primary: AppColors.purple,
      secondary: AppColors.orange,
      surface: AppColors.canvas,
      onSurface: AppColors.ink,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: AppColors.ink,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.pearl,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      hintStyle: AppText.body(size: 14, color: AppColors.inkLight),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: AppColors.divider, width: 1.2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: AppColors.divider, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: AppColors.purple, width: 1.8),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: AppText.body(size: 13, color: AppColors.canvas, weight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.canvas,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    ),
  );
}
