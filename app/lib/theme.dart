import 'package:flutter/material.dart';

/// Cores do Repara aí! (as mesmas variáveis do styles.css do Make).
class AppColors {
  AppColors._();

  static const Color brand = Color(0xFF0F5F73);
  static const Color brandHover = Color(0xFF0A4455);
  static const Color teal = Color(0xFF0E7C6B);
  static const Color ink = Color(0xFF0F1F2A);
  static const Color subtle = Color(0xFFF4F8FA);
  static const Color border = Color(0xFFDCE5EA);
  static const Color secondary = Color(0xFF43545F);
  static const Color muted = Color(0xFF5F7280);
  static const Color soft = Color(0xFFE3F1F4);
  static const Color amber = Color(0xFFF2B705);
  static const Color error = Color(0xFFB3261E);
  static const Color errorBg = Color(0xFFFDECEA);
  static const Color okBg = Color(0xFFE1F4EF);
  static const Color whatsapp = Color(0xFF0D8548);
  static const Color whatsappDark = Color(0xFF0A6E3B);
  static const Color overlay = Color(0x660F1F2A);
  static const Color white = Color(0xFFFFFFFF);
  static const Color transparent = Color(0x00000000);

  /// Cor do texto de exemplo (placeholder) dos campos: a cor do texto com 50%.
  static const Color placeholder = Color(0x800F1F2A);
}

const String kFontFamily = 'Inter';

/// Atalho para os estilos de texto. [lineHeight] é a altura da linha em px,
/// como no CSS (ex.: 14px com line-height 22px → ts(14, lineHeight: 22)).
TextStyle ts(
  double size, {
  FontWeight weight = FontWeight.w400,
  Color color = AppColors.ink,
  double? lineHeight,
  double letterSpacing = 0,
  TextDecoration? decoration,
  double? decorationThickness,
}) {
  return TextStyle(
    fontFamily: kFontFamily,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: lineHeight == null ? null : lineHeight / size,
    leadingDistribution: TextLeadingDistribution.even,
    letterSpacing: letterSpacing,
    decoration: decoration,
    decorationColor: color,
    decorationThickness: decorationThickness,
  );
}

/// Títulos padrão do CSS (h1, h2, h3 e p).
TextStyle h2Style({double size = 18, Color color = AppColors.ink}) =>
    ts(size, weight: FontWeight.w600, color: color, lineHeight: 24, letterSpacing: -0.35);

TextStyle pStyle({double size = 14, Color color = AppColors.secondary, double lineHeight = 22}) =>
    ts(size, color: color, lineHeight: lineHeight);

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    fontFamily: kFontFamily,
    scaffoldBackgroundColor: AppColors.white,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      primary: AppColors.brand,
      surface: AppColors.white,
    ),
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.brand,
      selectionColor: Color(0x330F5F73),
      selectionHandleColor: AppColors.brand,
    ),
  );
}
