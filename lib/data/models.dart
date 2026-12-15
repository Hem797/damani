import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'text_clean.dart';

enum WarrantyStatus { active, expiring, expired }

/// تاريخ اليوم بدون وقت.
DateTime get today {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// أول وآخر سنة نقبلها من أي مصدر خارجي (رمز QR، إيميل، ملف نسخة، سحابة).
const minYear = 2000, maxYear = 2100;

/// يرجّع التاريخ لأقرب سنة معقولة. تاريخ خيالي (سنة 275760) كان يرمي خطأ في حساب نهاية الضمان،
/// فتوقف الشاشة الرئيسية كل ما ينفتح التطبيق.
DateTime safeDate(DateTime d) => d.year < minYear ? DateTime(minYear) : d.year > maxYear ? DateTime(maxYear) : d;

/// أكبر مبلغ نخزّنه (نفس حد firestore.rules).
const maxStoredAmount = 100000000.0;

double _safePrice(num v) => v.isFinite && v >= 0 ? (v > maxStoredAmount ? maxStoredAmount : v.toDouble()) : 0;

// ─────────────────────────────── تنسيق التواريخ بالعربي ───────────────────────────────

const arMonths = ['يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'];
const arMonthsShort = ['ينا', 'فبر', 'مار', 'أبر', 'ماي', 'يون', 'يول', 'أغس', 'سبت', 'أكت', 'نوف', 'ديس'];

String fmtDate(DateTime d) => '${d.day} ${arMonths[d.month - 1]} ${d.year}';
String fmtDateShort(DateTime d) => d.year == today.year ? '${d.day} ${arMonths[d.month - 1]}' : fmtDate(d);
String fmtMonth(DateTime d) => '${arMonths[d.month - 1]} ${d.year}';
String fmtTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'ص' : 'م'}';
}

/// «يوم واحد»، «يومان»، «5 أيام»، «16 يومًا».
String daysWord(int n) => n == 1
    ? 'يوم واحد'
    : n == 2
        ? 'يومان'
        : n <= 10
            ? '$n أيام'
            : '$n يومًا';

/// «6 أشهر»، «سنة»، «سنتان»، «3 سنوات».
String monthsWord(int m) {
  if (m % 12 == 0) {
    final y = m ~/ 12;
    return y == 1 ? 'سنة' : y == 2 ? 'سنتان' : y <= 10 ? '$y سنوات' : '$y سنة';
  }
  return m == 1 ? 'شهر' : m == 2 ? 'شهران' : m <= 10 ? '$m أشهر' : '$m شهرًا';
}

/// «يومًا متبقيًا» / «أيام متبقية» حسب العدد.
String daysLeftLabel(int n) => n >= 3 && n <= 10 ? 'أيام متبقية' : n == 2 ? 'يومان متبقيان' : n == 1 ? 'يوم متبقٍ' : 'يومًا متبقيًا';
String monthsLeftLabel(int n) => n >= 3 && n <= 10 ? 'أشهر متبقية' : n == 2 ? 'شهران متبقيان' : n == 1 ? 'شهر متبقٍ' : 'شهرًا متبقيًا';

String relativeDay(DateTime d) {
  final diff = today.difference(dateOnly(d)).inDays;
  if (diff == 0) return 'اليوم';
  if (diff == 1) return 'أمس';
  const days = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  if (diff < 7) return days[d.weekday - 1];
  return fmtDateShort(d);
}

// ─────────────────────────────── الفئات ───────────────────────────────

const categories = ['إلكترونيات', 'أجهزة منزلية', 'أثاث', 'ملابس', 'أخرى'];

Tone categoryTone(String c) => switch (c) {
      'إلكترونيات' => Tone.primary,
      'أجهزة منزلية' => Tone.gold,
      'أثاث' => Tone.coral,
      'ملابس' => Tone.indigo,
      _ => Tone.sky,
    };

Color categoryColor(String c) => switch (c) {
      'إلكترونيات' => AppColors.primary600,
      'أجهزة منزلية' => AppColors.gold500,
      'أثاث' => AppColors.chartIndigo,
      _ => AppColors.chartCoral,
    };

/// أيقونة المنتج حسب اسمه، وإلا حسب فئته.
IconData iconFor(String name, String category) {
  const keys = <(List<String>, IconData)>[
    (['غسال', 'نشاف'], Icons.local_laundry_service_outlined),
    (['مكيف', 'تكييف'], Icons.ac_unit_rounded),
    (['سماع', 'ايربود', 'إيربود'], Icons.headphones_outlined),
    (['جوال', 'هاتف', 'ايفون', 'آيفون', 'جالكسي'], Icons.smartphone_outlined),
    (['لابتوب', 'حاسب', 'كمبيوتر', 'ماك'], Icons.laptop_outlined),
    (['تلفزيون', 'تلفاز'], Icons.tv_outlined),
    (['شاشة'], Icons.desktop_windows_outlined),
    (['ساعة'], Icons.watch_outlined),
    (['كاميرا'], Icons.photo_camera_outlined),
    (['مكنسة'], Icons.cleaning_services_outlined),
    (['ثلاج', 'فريزر'], Icons.kitchen_outlined),
    (['فرن', 'مايكرو'], Icons.microwave_outlined),
    (['خلاط', 'عصار', 'قهوة'], Icons.blender_outlined),
    (['سخان'], Icons.water_drop_outlined),
    (['مكتب', 'طاولة'], Icons.desk_outlined),
    (['كرسي', 'كنب'], Icons.chair_outlined),
    (['سرير'], Icons.bed_outlined),
    (['جهاز ألعاب', 'بلايستيشن', 'سوني', 'اكس بوكس'], Icons.sports_esports_outlined),
    (['تابلت', 'ايباد', 'آيباد'], Icons.tablet_android_outlined),
  ];
  for (final (words, icon) in keys) {
    if (words.any(name.contains)) return icon;
  }
  return switch (category) {
    'إلكترونيات' => Icons.devices_other_outlined,
    'أجهزة منزلية' => Icons.kitchen_outlined,
    'أثاث' => Icons.chair_outlined,
    'ملابس' => Icons.checkroom_outlined,
    _ => Icons.inventory_2_outlined,
  };
}

// ─────────────────────────────── المنتج / الفاتورة ───────────────────────────────

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.store,
    required this.category,
    required this.price,
    required this.purchased,
    required this.warrantyMonths,
    required this.addedAt,
    this.vat,
    this.returnDays = 0,
    this.invoiceNo,
    this.vatNo,
    this.serial,
    this.invoiceImage,
    this.warrantyImage,
    this.reminders = const [30, 7, 1],
    this.fromQr = false,
  });

  final String id, name, store, category;
  final double price;
  final double? vat;
  final DateTime purchased, addedAt;
  final int warrantyMonths;

  /// مهلة الاسترجاع بالأيام (0 = بدون تنبيه).
  final int returnDays;
  final String? invoiceNo, vatNo, serial, invoiceImage, warrantyImage;

  /// التذكير قبل انتهاء الضمان بعدد الأيام (فارغة = بدون تذكير).
  final List<int> reminders;
  final bool fromQr;

  // ── قيم محسوبة ──
  double get vatAmount => vat ?? price * 15 / 115;
  DateTime get ends => DateTime(purchased.year, purchased.month + warrantyMonths, purchased.day);
  int get totalDays => ends.difference(purchased).inDays;
  int get daysLeft => ends.difference(today).inDays;
  WarrantyStatus get status => daysLeft < 0
      ? WarrantyStatus.expired
      : daysLeft <= 30
          ? WarrantyStatus.expiring
          : WarrantyStatus.active;

  /// الأيام الباقية على مهلة الاسترجاع (null إذا انتهت أو غير مفعلة).
  int? get returnDaysLeft {
    if (returnDays <= 0) return null;
    final left = returnDays - today.difference(dateOnly(purchased)).inDays;
    return left > 0 ? left : null;
  }

  bool get addedToday => dateOnly(addedAt) == today;

  IconData get icon => iconFor(name, category);
  Tone get tone => switch (status) {
        WarrantyStatus.expiring => Tone.warning,
        WarrantyStatus.expired => Tone.danger,
        _ => categoryTone(category),
      };

  String get date => fmtDateShort(purchased);
  String get monthLabel => fmtMonth(purchased);

  /// الشارة المختصرة في القوائم.
  String? get badge {
    if (status == WarrantyStatus.expiring) return 'باقي ${daysWord(daysLeft)}';
    if (status == WarrantyStatus.expired) return null;
    final r = returnDaysLeft;
    if (r != null) return 'استرجاع: ${daysWord(r)}';
    if (addedToday) return 'جديد';
    return null;
  }

  Product copyWith({
    String? name,
    String? store,
    String? category,
    double? price,
    double? vat,
    DateTime? purchased,
    int? warrantyMonths,
    int? returnDays,
    String? invoiceNo,
    String? vatNo,
    String? serial,
    String? invoiceImage,
    String? warrantyImage,
    List<int>? reminders,
  }) =>
      Product(
        id: id,
        name: name ?? this.name,
        store: store ?? this.store,
        category: category ?? this.category,
        price: price ?? this.price,
        vat: vat ?? this.vat,
        purchased: purchased ?? this.purchased,
        warrantyMonths: warrantyMonths ?? this.warrantyMonths,
        addedAt: addedAt,
        returnDays: returnDays ?? this.returnDays,
        invoiceNo: invoiceNo ?? this.invoiceNo,
        vatNo: vatNo ?? this.vatNo,
        serial: serial ?? this.serial,
        invoiceImage: invoiceImage ?? this.invoiceImage,
        warrantyImage: warrantyImage ?? this.warrantyImage,
        reminders: reminders ?? this.reminders,
        fromQr: fromQr,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'store': store,
        'category': category,
        // رقم غير حقيقي (NaN/Infinity) يكسر الحفظ كله، فما ينحفظ
        'price': price.isFinite ? price : 0,
        'vat': vat != null && vat!.isFinite ? vat : null,
        'purchased': purchased.toIso8601String(),
        'addedAt': addedAt.toIso8601String(),
        'warrantyMonths': warrantyMonths,
        'returnDays': returnDays,
        'invoiceNo': invoiceNo,
        'vatNo': vatNo,
        'serial': serial,
        'invoiceImage': invoiceImage,
        'warrantyImage': warrantyImage,
        'reminders': reminders,
        'fromQr': fromQr,
      };

  /// الباب الوحيد لأي فاتورة تجي من ملف نسخة احتياطية أو من السحابة أو من ذاكرة الجوال (القاعدة 14):
  /// النصوص تنظّف، والتواريخ والأرقام ترجع لحدودها (نفس حدود firestore.rules)، عشان ولا قيمة توقف شاشة أو المزامنة.
  factory Product.fromJson(Map<String, dynamic> j) {
    final name = cleanText(j['name'] as String, max: TextLimits.name);
    final price = _safePrice(j['price'] as num);
    final vat = (j['vat'] as num?)?.toDouble();
    return Product(
      id: j['id'] as String,
      name: name.isEmpty ? 'بدون اسم' : name, // القواعد ترفض الاسم الفاضي وترفض معه الدفعة كلها
      store: cleanText(j['store'] as String, max: TextLimits.store),
      category: cleanText(j['category'] as String, max: TextLimits.label),
      price: price,
      vat: vat != null && vat.isFinite && vat >= 0 && vat <= price ? vat : null,
      purchased: safeDate(DateTime.parse(j['purchased'] as String)),
      addedAt: safeDate(DateTime.parse(j['addedAt'] as String)),
      warrantyMonths: (j['warrantyMonths'] as int).clamp(0, 600),
      returnDays: (j['returnDays'] as int? ?? 0).clamp(0, 365),
      invoiceNo: cleanOptional(j['invoiceNo'] as String?, max: TextLimits.invoiceNo),
      vatNo: cleanOptional(j['vatNo'] as String?, max: TextLimits.vatNo),
      serial: cleanOptional(j['serial'] as String?, max: TextLimits.serial),
      invoiceImage: j['invoiceImage'] as String?,
      warrantyImage: j['warrantyImage'] as String?,
      reminders: [for (final r in (j['reminders'] as List? ?? const [])) (r as int).clamp(0, 365)],
      fromQr: j['fromQr'] as bool? ?? false,
    );
  }
}

// ─────────────────────────────── طلب الضمان ───────────────────────────────

const claimStages = ['تم إرسال الطلب', 'بانتظار رد المتجر', 'استلام الجهاز للصيانة', 'قيد الإصلاح', 'تم الإصلاح'];

class Claim {
  const Claim({
    required this.id,
    required this.productId,
    required this.issue,
    required this.description,
    required this.via,
    required this.createdAt,
    this.stage = 1,
    this.images = const [],
  });

  final String id, productId, issue, description, via;
  final DateTime createdAt;

  /// المرحلة الحالية في [claimStages].
  final int stage;
  final List<String> images;

  bool get done => stage >= claimStages.length - 1;
  String get number => 'DM-${createdAt.year % 100}${createdAt.month.toString().padLeft(2, '0')}-${id.length >= 4 ? id.substring(id.length - 4) : id}';

  Claim withStage(int s) => Claim(id: id, productId: productId, issue: issue, description: description, via: via, createdAt: createdAt, stage: s, images: images);
  Claim withImages(List<String> l) => Claim(id: id, productId: productId, issue: issue, description: description, via: via, createdAt: createdAt, stage: stage, images: l);

  Map<String, dynamic> toJson() => {
        'id': id,
        'productId': productId,
        'issue': issue,
        'description': description,
        'via': via,
        'createdAt': createdAt.toIso8601String(),
        'stage': stage,
        'images': images,
      };

  factory Claim.fromJson(Map<String, dynamic> j) => Claim(
        id: j['id'] as String,
        productId: j['productId'] as String,
        issue: cleanText(j['issue'] as String, max: TextLimits.label),
        description: cleanMultiline(j['description'] as String, max: TextLimits.description),
        via: cleanText(j['via'] as String, max: TextLimits.label),
        createdAt: safeDate(DateTime.parse(j['createdAt'] as String)),
        stage: ((j['stage'] as int?) ?? 1).clamp(0, claimStages.length - 1),
        images: [for (final i in (j['images'] as List? ?? const [])) i as String],
      );
}

// ─────────────────────────────── الإشعارات ───────────────────────────────

enum NoticeKind { warranty, invoice, claim, report }

class AppNotice {
  const AppNotice({required this.id, required this.kind, required this.icon, required this.tone, required this.title, required this.body, required this.time, this.productId, this.claimId});
  final String id, title, body;
  final NoticeKind kind;
  final IconData icon;
  final Tone tone;
  final DateTime time;
  final String? productId, claimId;
}

/// بيانات فاتورة قبل الحفظ (من مسح QR أو الإدخال اليدوي).
class InvoiceDraft {
  const InvoiceDraft({this.store, this.vatNo, this.date, this.total, this.vat, this.image, this.fromQr = false, this.name, this.invoiceNo});
  final String? store, vatNo, image;

  /// من إيميل المتجر (الميزة 5): اسم المنتج ورقم الطلب — المستخدم يراجعها قبل الحفظ.
  final String? name, invoiceNo;
  final DateTime? date;
  final double? total, vat;
  final bool fromQr;
}
