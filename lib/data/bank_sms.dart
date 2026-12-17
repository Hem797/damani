import 'dart:convert';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'lang.dart';
import 'models.dart' show safeDate;
import 'text_clean.dart';

/// مصروف يومي (من رسالة البنك أو يدوي). ما فيه رقم بطاقة ولا رصيد ولا نص الرسالة (القاعدة 13).
class Expense {
  const Expense({required this.id, required this.amount, required this.merchant, required this.category, required this.date, this.source = 'sms'});

  final String id, merchant, category;
  final double amount;
  final DateTime date;

  /// 'sms' أو 'manual'.
  final String source;

  static const maxAmount = 1000000.0;
  static const maxMerchant = 60;

  /// لما ما ينعرف اسم المحل (القواعد ترفض الاسم الفاضي).
  static const unknownMerchant = 'غير معروف';

  /// الاسم اللي ينعرض: اسم المحل مثل ما هو، و«غير معروف» بلغة التطبيق.
  String get merchantName => merchant == unknownMerchant ? tr(unknownMerchant, 'Unknown') : merchant;

  Map<String, dynamic> toJson() => {'id': id, 'amount': amount, 'merchant': merchant, 'category': category, 'date': date.toIso8601String(), 'source': source};

  factory Expense.fromJson(Map<String, dynamic> j) {
    final merchant = cleanShort(j['merchant'] as String?, max: maxMerchant);
    return Expense(
      id: j['id'] as String,
      amount: (j['amount'] as num).toDouble(),
      merchant: merchant.isEmpty ? unknownMerchant : merchant,
      category: ExpenseCategory.valid(j['category'] as String?),
      date: safeDate(DateTime.parse(j['date'] as String)),
      source: j['source'] == 'manual' ? 'manual' : 'sms',
    );
  }

  Expense copyWith({double? amount, String? merchant, String? category, DateTime? date}) =>
      Expense(id: id, amount: amount ?? this.amount, merchant: merchant ?? this.merchant, category: category ?? this.category, date: date ?? this.date, source: source);
}

class ExpenseCategory {
  ExpenseCategory._();

  static const all = ['بقالة', 'مطاعم وقهوة', 'وقود وسيارة', 'تسوق', 'صحة', 'فواتير واشتراكات', 'سفر ومواصلات', 'ترفيه', 'أخرى'];

  static String valid(String? c) => all.contains(c) ? c! : 'أخرى';

  static IconData icon(String c) => switch (c) {
        'بقالة' => Icons.local_grocery_store_outlined,
        'مطاعم وقهوة' => Icons.restaurant_outlined,
        'وقود وسيارة' => Icons.local_gas_station_outlined,
        'تسوق' => Icons.shopping_bag_outlined,
        'صحة' => Icons.local_pharmacy_outlined,
        'فواتير واشتراكات' => Icons.receipt_outlined,
        'سفر ومواصلات' => Icons.flight_takeoff_outlined,
        'ترفيه' => Icons.movie_outlined,
        _ => Icons.more_horiz_rounded,
      };

  static Color color(String c) => switch (c) {
        'بقالة' => AppColors.success500,
        'مطاعم وقهوة' => AppColors.chartCoral,
        'وقود وسيارة' => AppColors.warning500,
        'تسوق' => AppColors.chartIndigo,
        'صحة' => AppColors.danger500,
        'فواتير واشتراكات' => AppColors.info500,
        'سفر ومواصلات' => AppColors.primary600,
        'ترفيه' => AppColors.gold500,
        _ => AppColors.textTertiary,
      };
}

/// عملية شراء طلعناها من رسالة البنك.
class BankPurchase {
  const BankPurchase({required this.amount, required this.merchant, required this.date});
  final double amount;
  final String merchant;
  final DateTime date;
}

/// ليش ما سجّلنا الرسالة (عشان نقول للمستخدم بوضوح).
enum SmsSkip { notPurchase, otpOrTransfer, noAmount, foreignCurrency, tooLong, duplicate }

/// يقرا رسائل شراء البنوك السعودية (الراجحي، الأهلي، الرياض، الإنماء، البلاد، الجزيرة، ساب، STC Pay وغيرها).
/// كل شي على الجوال؛ نص الرسالة ما ينحفظ.
class BankSms {
  BankSms._();

  static const maxLength = 1000;

  static final _ignore = RegExp(
    r'رمز\s*(?:التحقق|التفعيل|الدخول|سري)|كلمة\s*(?:المرور|السر)|\bOTP\b|verification|one[- ]time|حوال|تحويل|transfer|إيداع|ايداع|deposit|راتب|salary|استرداد|مسترد|refund|reversal|عكس\s*عملية|مرفوض|رفض|declined|غير\s*كاف|insufficient|سحب\s*نقدي|cash\s*withdrawal|\bATM\b|صراف',
    caseSensitive: false,
  );
  static final _purchase = RegExp(
    r'شراء|مشتريات|purchase|\bPOS\b|نقاط\s*البيع|apple\s*pay|أبل\s*باي|ابل\s*باي|مدى\s*باي|mada\s*pay|سداد|مدفوعات|دفع|payment|paid|خصم\s*مبلغ|debited',
    caseSensitive: false,
  );

  static const _num = r'(?<![0-9.,])([0-9]{1,3}(?:,[0-9]{3})+(?:\.[0-9]{1,2})?|[0-9]{1,9}(?:\.[0-9]{1,2})?)(?![0-9])';
  static const _sar = r'(?:SAR|SR|ر\.?\s?س\.?|ريال(?:\s*سعودي)?)';
  static const _foreign = r'(?:USD|US\$|\$|EUR|€|GBP|£|AED|درهم|KWD|BHD|QAR|OMR|EGP|دولار|يورو)';

  static final _labeled = RegExp('(?:مبلغ|المبلغ|بمبلغ|بقيمة|قيمة|amount|amt)\\s*[:：]?\\s*($_sar|$_foreign)?\\s*$_num\\s*($_sar|$_foreign)?', caseSensitive: false);
  static final _sarBefore = RegExp('$_sar\\s*$_num', caseSensitive: false);
  static final _sarAfter = RegExp('$_num\\s*$_sar', caseSensitive: false);
  static final _foreignAny = RegExp(_foreign, caseSensitive: false);

  static final _merchantLabel = RegExp(
    r'(?:^|[\s\n])(?:(?<=^|\n)من(?=\s+(?!حساب|بطاق|رصيد|ال(?:حساب|بطاق|رصيد)))|لدى|عند|التاجر|اسم\s*التاجر|المتجر|اسم\s*المتجر|الجهة|merchant|at|من\s*[:：]|from\s*[:：]|لـ|إلى\s*[:：]|to\s*[:：])\s*[:：]?\s*([^\n]{2,80})',
    caseSensitive: false,
  );
  // \b ما يشتغل مع الحروف العربية، فنستخدم (?=\s|:|$)
  static final _merchantStop = RegExp(r'\s+(?:في|بتاريخ|تاريخ|يوم|الساعة|on|date|بطاقة|card|الرصيد|رصيد|balance|avl|المتبقي|بمبلغ|مبلغ|amount)(?=\s|[:：]|$).*$|[،,;].*$', caseSensitive: false);

  /// يطلع عملية الشراء من الرسالة، أو سبب التجاهل.
  static (BankPurchase?, SmsSkip?) parse(String raw, {DateTime? received}) {
    if (raw.length > maxLength * 4) return (null, SmsSkip.tooLong);
    final text = squeeze(toLatinDigits(raw.replaceAll(controlAndBidi, ' '))).trim();
    final at = received ?? DateTime.now();
    if (_ignore.hasMatch(text)) return (null, SmsSkip.otpOrTransfer);
    if (!_purchase.hasMatch(text)) return (null, SmsSkip.notPurchase);

    final amount = _amount(text);
    if (amount == null) {
      return (null, _foreignAny.hasMatch(text) ? SmsSkip.foreignCurrency : SmsSkip.noAmount);
    }
    return (BankPurchase(amount: amount, merchant: _merchant(text), date: _date(text, at)), null);
  }

  static double? _amount(String text) {
    double? ok(String? s) {
      final v = double.tryParse((s ?? '').replaceAll(',', ''));
      return v == null || v <= 0 || v > Expense.maxAmount ? null : v;
    }

    for (final m in _labeled.allMatches(text)) {
      final cur = '${m.group(1) ?? ''}${m.group(3) ?? ''}';
      if (cur.isNotEmpty && _foreignAny.hasMatch(cur) && !RegExp(_sar, caseSensitive: false).hasMatch(cur)) continue; // عملة أجنبية: ندوّر على المقابل بالريال
      final v = ok(m.group(2));
      if (v != null) return v;
    }
    for (final r in [_sarBefore, _sarAfter]) {
      for (final m in r.allMatches(text)) {
        final v = ok(m.group(1));
        if (v != null) return v;
      }
    }
    return null;
  }

  static String _merchant(String text) {
    for (final m in _merchantLabel.allMatches(text)) {
      var s = m.group(1)!.replaceFirst(_merchantStop, '');
      s = s.replaceAll(RegExp(r'[*xX#]*\d{4,}'), ' '); // ما نحفظ أرقام بطاقات أو حسابات
      s = s.replaceAll(RegExp(r'^[\s:：\-–]+|[\s.:：\-–]+$'), '');
      s = cleanShort(s, max: Expense.maxMerchant);
      if (s.length >= 2 && RegExp(r'[A-Za-z؀-ۿ]').hasMatch(s) && !_purchase.hasMatch(s.toLowerCase()) && !RegExp(r'^(?:بطاقة|card|مدى|mada|visa|فيزا)', caseSensitive: false).hasMatch(s)) return s;
    }
    return Expense.unknownMerchant;
  }

  /// التاريخ من الرسالة لو موجود (بأقرب تفسير لوقت وصولها)، وإلا وقت الوصول.
  static DateTime _date(String text, DateTime at) {
    final time = RegExp(r'(?<!\d)([01]?\d|2[0-3]):([0-5]\d)(?!\d)').firstMatch(text);
    final h = time == null ? at.hour : int.parse(time.group(1)!);
    final mi = time == null ? at.minute : int.parse(time.group(2)!);
    final candidates = <DateTime>[];
    void add(int y, int mo, int d) {
      if (y < 100) y += 2000;
      if (mo < 1 || mo > 12 || d < 1 || d > 31) return;
      final dt = DateTime(y, mo, d, h, mi);
      if (dt.month == mo) candidates.add(dt);
    }

    for (final m in RegExp(r'(?<!\d)(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?!\d)').allMatches(text)) {
      add(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
    }
    if (candidates.isEmpty) {
      for (final m in RegExp(r'(?<!\d)(\d{1,2})[-/.](\d{1,2})[-/.](\d{2}|\d{4})(?!\d)').allMatches(text)) {
        final a = int.parse(m.group(1)!), b = int.parse(m.group(2)!), c = int.parse(m.group(3)!);
        add(c, b, a); // يوم-شهر-سنة
        add(c, a, b); // شهر-يوم-سنة
        if (m.group(3)!.length == 2) add(a, b, c); // سنة-شهر-يوم (yy-mm-dd)
      }
    }
    final valid = candidates.where((d) => !d.isAfter(at.add(const Duration(days: 1))) && at.difference(d).inDays <= 90).toList()
      ..sort((x, y) => (at.difference(x).inMinutes.abs()).compareTo(at.difference(y).inMinutes.abs()));
    return valid.isEmpty ? at : valid.first;
  }
}

/// التصنيف التلقائي من اسم المحل. لو المستخدم صنّف نفس المحل قبل، ناخذ تصنيفه هو.
class ExpenseCategorizer {
  ExpenseCategorizer._();

  static const _rules = <String, List<String>>{
    'بقالة': [
      'بنده', 'panda', 'الدانوب', 'danube', 'التميمي', 'tamimi', 'بن داود', 'bindawood', 'العثيم', 'othaim', 'كارفور', 'carrefour', 'لولو', 'lulu',
      'نستو', 'nesto', 'المزرعه', 'farm superstore', 'سوبرماركت', 'supermarket', 'هايبر', 'hyper', 'بقاله', 'grocery', 'تموينات', 'tamweenat', 'tamwinat', 'tamwenat', 'نينجا', 'ninja', 'نعناع', 'nana',
      'اسواق', 'markets', 'خضار', 'ملحمه', 'مخبز', 'bakery',
    ],
    'مطاعم وقهوة': [
      'مطعم', 'restaurant', 'كافيه', 'cafe', 'coffee', 'قهوه', 'كوفي', 'هرفي', 'herfy', 'البيك', 'albaik', 'al baik', 'ماكدونالدز', 'mcdonald', 'كنتاكي', 'kfc',
      'برجر', 'burger', 'بيتزا', 'pizza', 'شاورما', 'shawarma', 'starbucks', 'ستاربكس', 'دانكن', 'dunkin', 'كودو', 'kudu', 'هنقرستيشن', 'hungerstation', 'جاهز', 'jahez',
      'مرسول', 'mrsool', 'كيتا', 'keeta', 'the chefz', 'شيفز', 'بارنز', 'barns', 'tim hortons', 'هورتنز', 'dr.cafe', 'دكتور كيف', 'ofd', 'half million', 'مشويات', 'حلويات', 'sweets',
    ],
    'وقود وسيارة': [
      'ساسكو', 'sasco', 'الدريس', 'aldrees', 'al drees', 'بترومين', 'petromin', 'نفط', 'fuel', 'petrol', 'محطه', 'بنزين', 'وقود', 'غسيل سيارات', 'car wash',
      'قطع غيار', 'كفرات', 'tyres', 'tires', 'zaitk', 'زيتك', 'جوجو', 'meemo',
    ],
    'تسوق': [
      'امازون', 'amazon', 'نون', 'noon', 'جرير', 'jarir', 'اكسترا', 'extra', 'شي ان', 'shein', 'نمشي', 'namshi', 'سنتربوينت', 'centrepoint', 'ايكيا', 'ikea',
      'h&m', 'zara', 'زارا', 'مول', 'mall', 'ساكو', 'saco', 'هوم سنتر', 'home centre', 'max fashion', 'العطور', 'عطور', 'perfume', 'ترينديول', 'trendyol',
      'علي اكسبرس', 'aliexpress', 'temu', 'تيمو', 'ابل ستور', 'apple store', 'اكسسوارات',
    ],
    'صحة': ['صيدليه', 'pharmacy', 'النهدي', 'nahdi', 'الدواء', 'dawaa', 'مستشفى', 'hospital', 'عياده', 'clinic', 'مختبر', 'طبي', 'medical', 'dental', 'اسنان', 'بصريات', 'optic'],
    'فواتير واشتراكات': [
      'stc', 'اس تي سي', 'موبايلي', 'mobily', 'زين', 'zain', 'سداد', 'sadad', 'كهرباء', 'electricity', 'المياه', 'water', 'سلام موبايل', 'salam mobile', 'فيرجن', 'virgin',
      'ليبارا', 'lebara', 'google', 'قوقل', 'apple.com', 'itunes', 'icloud', 'netflix', 'نتفليكس', 'شاهد', 'shahid', 'spotify', 'سبوتيفاي', 'osn', 'anghami', 'انغامي',
      'youtube', 'chatgpt', 'openai', 'microsoft', 'مايكروسوفت', 'absher', 'ابشر',
    ],
    'سفر ومواصلات': [
      'اوبر', 'uber', 'careem', 'bolt', 'بولت', 'جيني', 'jeeny', 'طيران', 'airline', 'airways', 'الخطوط', 'saudia', 'flynas', 'طيران ناس', 'flyadeal', 'اديل',
      'فندق', 'hotel', 'booking', 'airbnb', 'قطار', 'sar train', 'almosafer', 'المسافر', 'مواقف', 'parking', 'تذاكر سفر',
    ],
    'ترفيه': ['سينما', 'cinema', 'vox', 'موفي', 'muvi', 'amc', 'ملاهي', 'بوليفارد', 'boulevard', 'playstation', 'steam', 'gaming', 'العاب', 'webook', 'ويبوك', 'نادي', 'gym', 'fitness'],
  };

  /// نطبّع الأسماء: حروف صغيرة، بدون تشكيل، وتوحيد الألف والتاء المربوطة والياء.
  static String normalize(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[ً-ْـ]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static bool _has(String merchant, String word) {
    final w = normalize(word);
    if (RegExp(r'^[a-z0-9 .&]+$').hasMatch(w)) {
      return RegExp('(?:^|[^a-z0-9])${RegExp.escape(w)}(?:[^a-z0-9]|\$)').hasMatch(merchant); // كلمة كاملة بالإنجليزي
    }
    // الكلمات العربية القصيرة (مثل «نون» و«زين») لازم تكون كلمة كاملة (مع «ال» اختيارية)، عشان ما تطابق «قانون» أو «بنزين»
    if (w.replaceAll(' ', '').length <= 4) {
      return RegExp('(?:^|[^\u0621-\u064A])(?:ال)?${RegExp.escape(w)}(?:[^\u0621-\u064A]|\$)').hasMatch(merchant);
    }
    return merchant.contains(w);
  }

  /// اسم المحل فيه وحدة من هذي الكلمات؟
  static bool mentions(String merchant, Iterable<String> words) {
    final m = normalize(merchant);
    return words.any((w) => _has(m, w));
  }

  /// التصنيف: أول شي اللي اختاره المستخدم لنفس المحل، وبعدها الكلمات المعروفة، وإلا «أخرى».
  static String categorize(String merchant, {Iterable<Expense> history = const []}) {
    final m = normalize(merchant);
    Expense? last;
    for (final e in history) {
      if (normalize(e.merchant) == m && (last == null || e.date.isAfter(last.date))) last = e;
    }
    if (last != null && m != normalize(Expense.unknownMerchant)) return last.category;
    for (final e in _rules.entries) {
      for (final w in e.value) {
        if (_has(m, w)) return e.key;
      }
    }
    return 'أخرى';
  }
}

/// رسائل البنك اللي وصلت من «الاختصارات» (iPhone) أو من BankSmsReceiver.kt والمشاركة (Android) وتنتظر التطبيق يفتح.
/// تنحفظ مؤقتًا على الجوال بس، وتنمسح أول ما تنقرا.
class BankInbox {
  BankInbox._();

  /// نفس المفتاح في ios/Runner/BankMessageIntent.swift و BankInbox.kt (مع بادئة flutter.).
  static const key = 'damani.pendingSms';

  /// التسجيل التلقائي شغّال؟ (أندرويد — نفس المفتاح في BankInbox.kt)
  static const autoKey = 'damani.autoSms';
  static const maxPending = 50;

  /// كل رسالة مع وقت وصولها. النسخ القديمة كانت تحفظ النص لحاله، فنقبل الشكلين.
  static List<(String, DateTime?)> decode(String? raw) => _entries(raw).map(_entry).nonNulls.toList();

  /// اللي باقي بعد ما ننقرا أول [done] رسالة (رسائل وصلت وإحنا نقرا)، أو null لو خلصت.
  static String? rest(String? raw, int done) {
    final left = [for (final e in _entries(raw)) if (_entry(e) != null) e].skip(done).toList();
    return left.isEmpty ? null : jsonEncode(left);
  }

  static List<dynamic> _entries(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final j = jsonDecode(raw);
      return j is List ? j.take(maxPending).toList() : const [];
    } catch (_) {
      return const [];
    }
  }

  static (String, DateTime?)? _entry(dynamic e) {
    final text = e is Map ? e['t'] : e;
    if (text is! String || text.isEmpty) return null;
    final at = e is Map ? e['at'] : null;
    DateTime? time;
    if (at is int && at > 0 && at <= DateTime.now().millisecondsSinceEpoch) time = DateTime.fromMillisecondsSinceEpoch(at);
    return (text.length > BankSms.maxLength ? text.substring(0, BankSms.maxLength) : text, time);
  }
}
