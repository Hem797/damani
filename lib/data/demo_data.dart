import 'dart:convert';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum WarrantyStatus { active, expiring, expired }

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.store,
    required this.category,
    required this.icon,
    required this.tone,
    required this.price,
    required this.date,
    required this.status,
    this.vat,
    this.bought,
    this.ends,
    this.daysLeft,
    this.invoiceNo,
    this.vatNo,
    this.serial,
    this.badge,
    this.month,
  });

  final String id, name, store, category, date;
  final IconData icon;
  final Tone tone;
  final double price;
  final WarrantyStatus status;
  final double? vat;
  final String? bought, ends, invoiceNo, vatNo, serial, badge, month;
  final int? daysLeft;

  double get vatAmount => vat ?? price * 15 / 115;
}

/// بيانات تجريبية — نفس البيانات المستخدمة في تصميم Figma.
class DemoData {
  DemoData._();

  static const userName = 'عبدالله الشهري';
  static const userPhone = '\u200E+966 55 123 4821\u200E';

  static const washer = Product(
    id: 'washer', name: 'غسالة أوتوماتيك 9 كيلو', store: 'بيت الأجهزة', category: 'أجهزة منزلية',
    icon: Icons.local_laundry_service_outlined, tone: Tone.warning, price: 2399, vat: 312.91,
    date: '25 نوفمبر 2024', bought: '25 نوفمبر 2024', ends: '25 نوفمبر 2026', daysLeft: 8,
    status: WarrantyStatus.expiring, invoiceNo: 'INV-24-118842', vatNo: '300456789100003',
    serial: 'WM9-8KX2-55419', badge: 'باقي 8 أيام', month: 'attention',
  );
  static const ac = Product(
    id: 'ac', name: 'مكيف سبليت 18 ألف وحدة', store: 'عالم التبريد', category: 'أجهزة منزلية',
    icon: Icons.ac_unit_rounded, tone: Tone.warning, price: 2850, date: '3 ديسمبر 2024',
    bought: '3 ديسمبر 2024', ends: '3 ديسمبر 2026', daysLeft: 16, status: WarrantyStatus.expiring,
    invoiceNo: 'INV-24-120931', vatNo: '300987654300003', serial: 'AC18-SP-90112', badge: 'باقي 16 يومًا', month: 'attention',
  );
  static const headphones = Product(
    id: 'headphones', name: 'سماعة لاسلكية', store: 'عالم التقنية', category: 'إلكترونيات',
    icon: Icons.headphones_outlined, tone: Tone.indigo, price: 449, date: '15 نوفمبر',
    bought: '15 نوفمبر 2026', ends: '15 نوفمبر 2027', daysLeft: 346, status: WarrantyStatus.active,
    invoiceNo: 'TW-26-004102', vatNo: '310122393500003', serial: 'HP-WL-22871', badge: 'استرجاع: 5 أيام', month: 'نوفمبر 2026',
  );
  static const phone = Product(
    id: 'phone', name: 'جوال ذكي 256 جيجا', store: 'عالم التقنية', category: 'إلكترونيات',
    icon: Icons.smartphone_outlined, tone: Tone.primary, price: 3799, date: '2 نوفمبر',
    bought: '2 نوفمبر 2026', ends: '2 نوفمبر 2028', daysLeft: 699, status: WarrantyStatus.active,
    invoiceNo: 'TW-26-003877', vatNo: '310122393500003', serial: 'SP-256-71920', month: 'نوفمبر 2026',
  );
  static const vacuum = Product(
    id: 'vacuum', name: 'مكنسة روبوت', store: 'بيت الأجهزة', category: 'أجهزة منزلية',
    icon: Icons.cleaning_services_outlined, tone: Tone.gold, price: 1299, date: '14 أكتوبر',
    bought: '14 أكتوبر 2026', ends: '14 أكتوبر 2028', daysLeft: 680, status: WarrantyStatus.active,
    invoiceNo: 'INV-26-140021', vatNo: '300456789100003', serial: 'RV-X2-11408', month: 'أكتوبر 2026',
  );
  static const desk = Product(
    id: 'desk', name: 'مكتب خشبي', store: 'ركن الأثاث', category: 'أثاث',
    icon: Icons.desk_outlined, tone: Tone.coral, price: 890, date: '8 أغسطس',
    bought: '8 أغسطس 2026', ends: '8 أغسطس 2027', daysLeft: 247, status: WarrantyStatus.active,
    invoiceNo: 'RF-26-000981', vatNo: '311045672800003', serial: 'DSK-140-0093', month: 'أكتوبر 2026',
  );
  static const monitor = Product(
    id: 'monitor', name: 'شاشة ألعاب 27 بوصة', store: 'عالم التقنية', category: 'إلكترونيات',
    icon: Icons.desktop_windows_outlined, tone: Tone.primary, price: 1149, vat: 149.87,
    date: '17 نوفمبر 2026', bought: '17 نوفمبر 2026', ends: '17 نوفمبر 2028', daysLeft: 730,
    status: WarrantyStatus.active, invoiceNo: 'TW-26-004417', vatNo: '310122393500003',
    serial: 'GM27-QHD-77310', badge: 'جديد', month: 'نوفمبر 2026',
  );

  static const all = [washer, ac, headphones, phone, vacuum, desk];
  static const expiringSoon = [washer, ac];
  static const recent = [headphones, phone, vacuum];

  static const yearTotal = 25557.0;
  static const vatPaid = 3333.0;
  static const months = [
    ('ينا', 1240.0), ('فبر', 5020.0), ('مار', 980.0), ('أبر', 1610.0), ('ماي', 2150.0), ('يون', 2890.0),
    ('يول', 1320.0), ('أغس', 1760.0), ('سبت', 1140.0), ('أكت', 2050.0), ('نوف', 5397.0),
  ];
  static const categories = [
    ('إلكترونيات', 0.46, AppColors.primary600),
    ('أجهزة منزلية', 0.34, AppColors.gold500),
    ('أثاث', 0.08, AppColors.chartIndigo),
    ('أخرى', 0.12, AppColors.chartCoral),
  ];

  /// رمز QR بصيغة هيئة الزكاة والضريبة (TLV + Base64) لفاتورة تجريبية.
  static String zatcaQr({
    String seller = 'عالم التقنية',
    String vatNo = '310122393500003',
    String time = '2026-11-17T18:42:10Z',
    String total = '1149.00',
    String vat = '149.87',
  }) {
    final bytes = <int>[];
    final fields = [seller, vatNo, time, total, vat];
    for (var i = 0; i < fields.length; i++) {
      final v = utf8.encode(fields[i]);
      bytes
        ..add(i + 1)
        ..add(v.length)
        ..addAll(v);
    }
    return base64Encode(bytes);
  }

  /// قراءة رمز QR الضريبي — يُستخدم عند المسح الحقيقي بالكاميرا لاحقًا.
  static Map<int, String> parseZatcaQr(String qr) {
    final bytes = base64.decode(qr);
    final out = <int, String>{};
    var i = 0;
    while (i + 2 <= bytes.length) {
      final tag = bytes[i], len = bytes[i + 1];
      if (i + 2 + len > bytes.length) break;
      out[tag] = utf8.decode(bytes.sublist(i + 2, i + 2 + len));
      i += 2 + len;
    }
    return out;
  }
}
