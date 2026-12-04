import 'package:flutter/material.dart';

/// ألوان الهوية — نفس الـ Color Styles في ملف Figma.
class AppColors {
  AppColors._();
  static const primary50 = Color(0xFFECF8F5);
  static const primary100 = Color(0xFFD3F0E9);
  static const primary200 = Color(0xFFA7E0D3);
  static const primary300 = Color(0xFF6FC9B6);
  static const primary400 = Color(0xFF34AE96);
  static const primary500 = Color(0xFF13957E);
  static const primary600 = Color(0xFF0C7A68);
  static const primary700 = Color(0xFF0A6255);
  static const primary800 = Color(0xFF094E45);
  static const primary900 = Color(0xFF073B35);

  static const gold100 = Color(0xFFFDF1D8);
  static const gold500 = Color(0xFFF2B441);
  static const gold700 = Color(0xFF8A5A00);

  static const success50 = Color(0xFFE7F6EC);
  static const success500 = Color(0xFF17A34A);
  static const warning50 = Color(0xFFFEF3E2);
  static const warning500 = Color(0xFFE58A0B);
  static const danger50 = Color(0xFFFDECEC);
  static const danger500 = Color(0xFFE5484D);
  static const info50 = Color(0xFFE8F0FE);
  static const info500 = Color(0xFF3B82F6);

  static const bg = Color(0xFFF4F7F6);
  static const surface = Color(0xFFFFFFFF);
  static const border = Color(0xFFE4EAE8);
  static const divider = Color(0xFFEEF2F1);
  static const textPrimary = Color(0xFF10201D);
  static const textSecondary = Color(0xFF5A6B67);
  static const textTertiary = Color(0xFF94A29F);

  static const chartIndigo = Color(0xFF6C63FF);
  static const chartCoral = Color(0xFFFF7A59);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF16A98F), Color(0xFF08564B)],
  );
  static const buttonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary500, primary700],
  );
}

/// ألوان أيقونات المنتجات (خلفية + لون).
enum Tone {
  primary(AppColors.primary50, AppColors.primary600),
  warning(AppColors.warning50, AppColors.warning500),
  danger(AppColors.danger50, AppColors.danger500),
  gold(AppColors.gold100, Color(0xFFB47B0E)),
  indigo(Color(0xFFEEEDFF), Color(0xFF5B52E0)),
  coral(Color(0xFFFFEFEA), Color(0xFFE3603C)),
  sky(Color(0xFFE6F4FE), Color(0xFF1E88D8));

  const Tone(this.bg, this.fg);
  final Color bg;
  final Color fg;
}

/// الظلال — نفس Effect Styles في Figma.
class AppShadows {
  AppShadows._();
  static const card = [
    BoxShadow(color: Color(0x0A10201D), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x0F10201D), blurRadius: 18, offset: Offset(0, 6)),
  ];
  static const float = [BoxShadow(color: Color(0x520C7A68), blurRadius: 20, offset: Offset(0, 8))];
  static const sheet = [BoxShadow(color: Color(0x2410201D), blurRadius: 30, offset: Offset(0, -10))];
  static const nav = [BoxShadow(color: Color(0x1210201D), blurRadius: 20, offset: Offset(0, -4))];
}

/// التسلسل الطباعي — نفس Text Styles في Figma.
class AppText {
  AppText._();
  static const _f = 'IBMPlexSansArabic';
  static const display = TextStyle(fontFamily: _f, fontSize: 30, fontWeight: FontWeight.w700, height: 40 / 30, color: AppColors.textPrimary);
  static const h1 = TextStyle(fontFamily: _f, fontSize: 24, fontWeight: FontWeight.w700, height: 34 / 24, color: AppColors.textPrimary);
  static const h2 = TextStyle(fontFamily: _f, fontSize: 20, fontWeight: FontWeight.w700, height: 30 / 20, color: AppColors.textPrimary);
  static const h3 = TextStyle(fontFamily: _f, fontSize: 17, fontWeight: FontWeight.w600, height: 26 / 17, color: AppColors.textPrimary);
  static const title = TextStyle(fontFamily: _f, fontSize: 15, fontWeight: FontWeight.w600, height: 22 / 15, color: AppColors.textPrimary);
  static const body = TextStyle(fontFamily: _f, fontSize: 14, fontWeight: FontWeight.w400, height: 22 / 14, color: AppColors.textPrimary);
  static const bodyMedium = TextStyle(fontFamily: _f, fontSize: 14, fontWeight: FontWeight.w500, height: 22 / 14, color: AppColors.textPrimary);
  static const caption = TextStyle(fontFamily: _f, fontSize: 12, fontWeight: FontWeight.w400, height: 18 / 12, color: AppColors.textSecondary);
  static const captionMedium = TextStyle(fontFamily: _f, fontSize: 12, fontWeight: FontWeight.w500, height: 18 / 12, color: AppColors.textSecondary);
  static const label = TextStyle(fontFamily: _f, fontSize: 11, fontWeight: FontWeight.w600, height: 16 / 11, color: AppColors.textPrimary);
  static const button = TextStyle(fontFamily: _f, fontSize: 15, fontWeight: FontWeight.w600, height: 22 / 15);
}

class AppTheme {
  AppTheme._();
  static ThemeData get light => ThemeData(
        useMaterial3: true,
        fontFamily: 'IBMPlexSansArabic',
        scaffoldBackgroundColor: AppColors.bg,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary600, primary: AppColors.primary600, surface: AppColors.surface),
        splashFactory: InkSparkle.splashFactory,
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.textPrimary,
          contentTextStyle: TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 13, fontWeight: FontWeight.w500, color: Colors.white),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
        ),
      );
}

/// تنسيق الأرقام بفواصل الآلاف (بدون حزم إضافية).
String fmt(num n, [int decimals = 0]) {
  final s = n.toStringAsFixed(decimals);
  final parts = s.split('.');
  final buf = StringBuffer();
  final digits = parts[0];
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return parts.length > 1 ? '$buf.${parts[1]}' : buf.toString();
}
