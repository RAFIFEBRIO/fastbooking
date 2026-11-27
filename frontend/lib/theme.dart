import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const brown = Color(0xFF5C3D2E);
  static const brownDark = Color(0xFF2B1E16);
  static const textMuted = Color(0xFF7A6A5E);
  static const cream = Color(0xFFF7F2EB);
  static const creamSoft = Color(0xFFFBF8F4);
  static const border = Color(0xFFEADFD3);
  static const green = Color(0xFF1E8E4E);
  static const red = Color(0xFFB3261E);
}

/// Gaya judul (serif)
TextStyle heading(double size, {Color color = AppColors.brownDark}) =>
    GoogleFonts.playfairDisplay(
      fontSize: size,
      fontWeight: FontWeight.w700,
      color: color,
    );

/// Gaya tulisan tangan (halaman sambutan)
TextStyle script(double size) =>
    GoogleFonts.sacramento(fontSize: size, color: AppColors.brownDark);

/// Transisi halaman: memudar sambil bergeser sedikit dari kanan
class _SlideFadeTransitionsBuilder extends PageTransitionsBuilder {
  const _SlideFadeTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0.06, 0), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}

ThemeData buildTheme() {
  const builder = _SlideFadeTransitionsBuilder();
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.brown,
      primary: AppColors.brown,
      onSurface: AppColors.brownDark,
    ),
    scaffoldBackgroundColor: Colors.white,
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {for (final p in TargetPlatform.values) p: builder},
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.brownDark,
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}