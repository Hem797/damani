import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// ألوان الهوية — نفس الـ Color Styles في ملف Figma، مع نسخة للوضع الليلي.
class AppColors {
  AppColors._();

  /// يتغير من إعدادات «حسابي» (تلقائي / فاتح / داكن).
  static bool dark = false;
  static Color _c(int light, int night) => Color(dark ? night : light);

  static Color get primary50 => _c(0xFFECF8F5, 0xFF12302A);
  static Color get primary100 => _c(0xFFD3F0E9, 0xFF173D36);
  static Color get primary200 => _c(0xFFA7E0D3, 0xFF1F5047);
  static Color get primary300 => _c(0xFF6FC9B6, 0xFF2E7A6B);
  static Color get primary400 => _c(0xFF34AE96, 0xFF34AE96);
  static Color get primary500 => _c(0xFF13957E, 0xFF1BA88E);
  static Color get primary600 => _c(0xFF0C7A68, 0xFF1A9C83);
  /// خلفية عليها نص أبيض: primary600 الليلي فاتح والأبيض عليه ما ينقرا زين.
  static Color get primaryFill => _c(0xFF0C7A68, 0xFF14806C);
  static Color get primary700 => _c(0xFF0A6255, 0xFF5CD0B5);
  static Color get primary800 => _c(0xFF094E45, 0xFF8FE0CC);
  static Color get primary900 => _c(0xFF073B35, 0xFFC2F0E4);

  static Color get gold100 => _c(0xFFFDF1D8, 0xFF332811);
  static const gold500 = Color(0xFFF2B441);
  static Color get gold700 => _c(0xFF8A5A00, 0xFFF2C46A);
  static Color get goldText => _c(0xFF5C3D00, 0xFFF7D58F);

  static Color get success50 => _c(0xFFE7F6EC, 0xFF11301D);
  static const success500 = Color(0xFF17A34A);
  static Color get successText => _c(0xFF0F7535, 0xFF5BD68A);
  static Color get warning50 => _c(0xFFFEF3E2, 0xFF35270F);
  static const warning500 = Color(0xFFE58A0B);
  static Color get warningText => _c(0xFF9A5B05, 0xFFF5B656);
  static Color get danger50 => _c(0xFFFDECEC, 0xFF3A1B1D);
  static const danger500 = Color(0xFFE5484D);
  /// نص أحمر (danger500 للأيقونات والحدود بس: تباينه ما يكفي للنص).
  static Color get dangerText => _c(0xFFC42B31, 0xFFFF7478);
  static const dangerFill = Color(0xFFD1343A);
  static Color get info50 => _c(0xFFE8F0FE, 0xFF172743);
  static const info500 = Color(0xFF3B82F6);

  static Color get bg => _c(0xFFF4F7F6, 0xFF0D1614);
  static Color get surface => _c(0xFFFFFFFF, 0xFF16211E);
  static Color get border => _c(0xFFE4EAE8, 0xFF263532);
  static Color get divider => _c(0xFFEEF2F1, 0xFF1F2C29);
  static Color get muted => _c(0xFFD3DBD8, 0xFF3A4A46);
  static Color get keypad => _c(0xFFE3E8E6, 0xFF1B2724);
  static Color get textPrimary => _c(0xFF10201D, 0xFFE6F0ED);
  static Color get textSecondary => _c(0xFF5A6B67, 0xFFA3B5B0);
  static Color get textTertiary => _c(0xFF62716D, 0xFF8B9E99);

  /// خلفية الإشعار السريع (Snackbar): داكنة في الوضعين.
  static Color get toast => _c(0xFF10201D, 0xFF2A3A36);

  static const chartIndigo = Color(0xFF6C63FF);
  static const chartCoral = Color(0xFFFF7A59);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF16A98F), Color(0xFF08564B)],
  );
  /// خلفية خفيفة لنص أبيض فوق التدرّج: تغمّق بدل ما تفتّح، عشان النص يبقى واضح.
  static final onGradient = const Color(0xFF08564B).withValues(alpha: 0.5);
  static const buttonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF13957E), Color(0xFF0A6255)],
  );
}

/// ألوان أيقونات المنتجات (خلفية + لون).
enum Tone {
  primary(0xFFECF8F5, 0xFF0C7A68, 0xFF12302A, 0xFF4CC3A8),
  warning(0xFFFEF3E2, 0xFFE58A0B, 0xFF35270F, 0xFFF5A33A),
  danger(0xFFFDECEC, 0xFFE5484D, 0xFF3A1B1D, 0xFFFF7478),
  gold(0xFFFDF1D8, 0xFFB47B0E, 0xFF332811, 0xFFF2C46A),
  indigo(0xFFEEEDFF, 0xFF5B52E0, 0xFF23214A, 0xFF9C96FF),
  coral(0xFFFFEFEA, 0xFFE3603C, 0xFF3A2019, 0xFFFF936F),
  sky(0xFFE6F4FE, 0xFF1E88D8, 0xFF142A3D, 0xFF5DB2F2);

  const Tone(this._bg, this._fg, this._bgDark, this._fgDark);
  final int _bg, _fg, _bgDark, _fgDark;
  Color get bg => Color(AppColors.dark ? _bgDark : _bg);
  Color get fg => Color(AppColors.dark ? _fgDark : _fg);
}

/// أيقونات شريط الحالة: فاتحة فوق الخلفية الغامقة، وغامقة فوق الفاتحة.
class StatusBar {
  StatusBar._();
  /// للشاشات والأجزاء الخضراء اللي تحت شريط الحالة.
  static Widget onDark({required Widget child}) => AnnotatedRegion<SystemUiOverlayStyle>(value: light, child: child);
  static const light = SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark, systemNavigationBarColor: Colors.transparent, systemNavigationBarIconBrightness: Brightness.light);
  static const dark = SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark, statusBarBrightness: Brightness.light, systemNavigationBarColor: Colors.transparent, systemNavigationBarIconBrightness: Brightness.dark);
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
  static TextStyle get display => TextStyle(fontFamily: _f, fontSize: 30, fontWeight: FontWeight.w700, height: 40 / 30, color: AppColors.textPrimary);
  static TextStyle get h1 => TextStyle(fontFamily: _f, fontSize: 24, fontWeight: FontWeight.w700, height: 34 / 24, color: AppColors.textPrimary);
  static TextStyle get h2 => TextStyle(fontFamily: _f, fontSize: 20, fontWeight: FontWeight.w700, height: 30 / 20, color: AppColors.textPrimary);
  static TextStyle get h3 => TextStyle(fontFamily: _f, fontSize: 17, fontWeight: FontWeight.w600, height: 26 / 17, color: AppColors.textPrimary);
  static TextStyle get title => TextStyle(fontFamily: _f, fontSize: 15, fontWeight: FontWeight.w600, height: 22 / 15, color: AppColors.textPrimary);
  static TextStyle get body => TextStyle(fontFamily: _f, fontSize: 14, fontWeight: FontWeight.w400, height: 22 / 14, color: AppColors.textPrimary);
  static TextStyle get bodyMedium => TextStyle(fontFamily: _f, fontSize: 14, fontWeight: FontWeight.w500, height: 22 / 14, color: AppColors.textPrimary);
  static TextStyle get caption => TextStyle(fontFamily: _f, fontSize: 12, fontWeight: FontWeight.w400, height: 18 / 12, color: AppColors.textSecondary);
  static TextStyle get captionMedium => TextStyle(fontFamily: _f, fontSize: 12, fontWeight: FontWeight.w500, height: 18 / 12, color: AppColors.textSecondary);
  static TextStyle get label => TextStyle(fontFamily: _f, fontSize: 11, fontWeight: FontWeight.w600, height: 16 / 11, color: AppColors.textPrimary);
  static const button = TextStyle(fontFamily: _f, fontSize: 15, fontWeight: FontWeight.w600, height: 22 / 15);
}

class AppTheme {
  AppTheme._();
  static ThemeData build(bool dark) {
    AppColors.dark = dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF0C7A68),
      brightness: dark ? Brightness.dark : Brightness.light,
      primary: AppColors.primary600,
      surface: AppColors.surface,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: dark ? Brightness.dark : Brightness.light,
      fontFamily: 'IBMPlexSansArabic',
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: scheme,
      // فلاتر يوسّع بين الحروف الإنجليزية من نفسه، وخطنا مضبوط بدونها (العربي ما يتأثر)
      typography: Typography.material2021(
        platform: defaultTargetPlatform,
        colorScheme: scheme,
        englishLike: Typography.englishLike2021.apply(letterSpacingFactor: 0),
      ),
      canvasColor: AppColors.surface,
      dialogTheme: DialogThemeData(backgroundColor: AppColors.surface),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: AppColors.surface),
      popupMenuTheme: PopupMenuThemeData(color: AppColors.surface),
      splashFactory: InkRipple.splashFactory,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.toast,
        contentTextStyle: const TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 13, fontWeight: FontWeight.w500, color: Colors.white),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
      ),
    );
  }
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
