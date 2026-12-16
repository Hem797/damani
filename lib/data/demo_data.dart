import 'dart:convert';

import 'models.dart';
import 'text_clean.dart';

/// بيانات تجريبية تُضاف أول مرة فقط، وتواريخها محسوبة من تاريخ اليوم
/// عشان يبان التطبيق دائمًا مثل تصميم Figma (منتجان ينتهي ضمانهما قريبًا، وواحد منتهي…).
class DemoData {
  DemoData._();

  /// هل العنصر من البيانات التجريبية؟ البيانات التجريبية ما ترتفع للسحابة أبد (القاعدة 13).
  static bool isDemoId(String id) => _ids.contains(id);
  static final Set<String> _ids = {for (final p in seed()) p.id};

  static List<Product> seed() {
    final t = today;
    DateTime ago(int days) => t.subtract(Duration(days: days));
    DateTime yearsAgo(int y, {int plusDays = 0}) => DateTime(t.year - y, t.month, t.day + plusDays);
    Product p(String id, String name, String store, String cat, double price, DateTime bought, int months,
            {String? inv, String? vatNo, String? serial, int returnDays = 0}) =>
        Product(
          id: id,
          name: name,
          store: store,
          category: cat,
          price: price,
          purchased: bought,
          warrantyMonths: months,
          addedAt: bought.add(const Duration(hours: 19)),
          returnDays: returnDays,
          invoiceNo: inv,
          vatNo: vatNo,
          serial: serial,
          fromQr: true,
        );

    return [
      p('washer', tr('غسالة أوتوماتيك 9 كيلو', 'Automatic washer 9 kg'), tr('بيت الأجهزة', 'Appliance House'), 'أجهزة منزلية', 2399, yearsAgo(2, plusDays: 8), 24,
          inv: 'INV-24-118842', vatNo: '300456789100003', serial: 'WM9-8KX2-55419'),
      p('ac', tr('مكيف سبليت 18 ألف وحدة', 'Split AC 18,000 BTU'), tr('عالم التبريد', 'Cooling World'), 'أجهزة منزلية', 2850, yearsAgo(2, plusDays: 16), 24,
          inv: 'INV-24-120931', vatNo: '300987654300003', serial: 'AC18-SP-90112'),
      p('headphones', tr('سماعة لاسلكية', 'Wireless headphones'), tr('عالم التقنية', 'Tech World'), 'إلكترونيات', 449, ago(2), 12,
          inv: 'TW-26-004102', vatNo: '310122393500003', serial: 'HP-WL-22871', returnDays: 7),
      p('phone', tr('جوال ذكي 256 جيجا', 'Smartphone 256 GB'), tr('عالم التقنية', 'Tech World'), 'إلكترونيات', 3799, ago(32), 24,
          inv: 'TW-26-003877', vatNo: '310122393500003', serial: 'SP-256-71920'),
      p('vacuum', tr('مكنسة روبوت', 'Robot vacuum'), tr('بيت الأجهزة', 'Appliance House'), 'أجهزة منزلية', 1299, ago(51), 24,
          inv: 'INV-26-140021', vatNo: '300456789100003', serial: 'RV-X2-11408'),
      p('camera', tr('كاميرا رقمية', 'Digital camera'), tr('عالم التقنية', 'Tech World'), 'إلكترونيات', 1890, ago(88), 24, inv: 'TW-26-002210', vatNo: '310122393500003'),
      p('desk', tr('مكتب خشبي', 'Wooden desk'), tr('ركن الأثاث', 'Furniture Corner'), 'أثاث', 890, ago(118), 12, inv: 'RF-26-000981', vatNo: '311045672800003', serial: 'DSK-140-0093'),
      p('fridge', tr('ثلاجة 18 قدم', 'Refrigerator 18 cu ft'), tr('بيت الأجهزة', 'Appliance House'), 'أجهزة منزلية', 3199, ago(160), 24, inv: 'INV-26-098812', vatNo: '300456789100003'),
      p('watch', tr('ساعة ذكية', 'Smartwatch'), tr('عالم التقنية', 'Tech World'), 'إلكترونيات', 899, ago(201), 12, inv: 'TW-26-001342', vatNo: '310122393500003'),
      p('chair', tr('كرسي مكتب طبي', 'Ergonomic office chair'), tr('ركن الأثاث', 'Furniture Corner'), 'أثاث', 650, ago(232), 12, inv: 'RF-26-000412', vatNo: '311045672800003'),
      p('laptop', tr('لابتوب 14 بوصة', 'Laptop 14-inch'), tr('عالم التقنية', 'Tech World'), 'إلكترونيات', 4299, ago(292), 24, inv: 'TW-26-000391', vatNo: '310122393500003'),
      p('tv', tr('تلفزيون 55 بوصة', 'Smart TV 55-inch'), tr('عالم التقنية', 'Tech World'), 'إلكترونيات', 2899, ago(338), 24, inv: 'TW-25-009120', vatNo: '310122393500003'),
      p('console', tr('جهاز ألعاب', 'Game console'), tr('عالم التقنية', 'Tech World'), 'إلكترونيات', 2199, ago(377), 24, inv: 'TW-25-008411', vatNo: '310122393500003'),
      p('sofa', tr('كنب زاوية', 'Corner sofa'), tr('ركن الأثاث', 'Furniture Corner'), 'أثاث', 3400, ago(415), 24, inv: 'RF-25-000233', vatNo: '311045672800003'),
      p('blender', tr('خلاط كهربائي', 'Electric blender'), tr('بيت الأجهزة', 'Appliance House'), 'أجهزة منزلية', 349, yearsAgo(1, plusDays: -40), 12, inv: 'INV-25-077120', vatNo: '300456789100003'),
    ];
  }

  /// رمز QR بصيغة هيئة الزكاة والضريبة (TLV + Base64) لفاتورة تجريبية.
  static String zatcaQr({
    String? seller,
    String vatNo = '310122393500003',
    String? time,
    String total = '1149.00',
    String vat = '149.87',
  }) {
    final bytes = <int>[];
    final fields = [seller ?? tr('عالم التقنية', 'Tech World'), vatNo, time ?? DateTime.now().toUtc().toIso8601String().split('.').first, total, vat];
    for (var i = 0; i < fields.length; i++) {
      final v = utf8.encode(fields[i]);
      bytes
        ..add(i + 1)
        ..add(v.length)
        ..addAll(v);
    }
    return base64Encode(bytes);
  }

  /// أكبر مبلغ فاتورة نقبله (10 مليون ريال).
  static const maxAmount = 10000000.0;

  /// قراءة رمز QR الضريبي (TLV). يرجع null إذا الرمز مو فاتورة ضريبية.
  static InvoiceDraft? parseZatcaQr(String qr) {
    try {
      final bytes = base64.decode(qr.trim());
      final out = <int, String>{};
      var i = 0;
      while (i + 2 <= bytes.length) {
        final tag = bytes[i], len = bytes[i + 1];
        if (i + 2 + len > bytes.length) break;
        out[tag] = utf8.decode(bytes.sublist(i + 2, i + 2 + len), allowMalformed: true);
        i += 2 + len;
      }
      // الرمز مصدر خارجي: الأرقام لازم تكون أرقام حقيقية بحدود معقولة (NaN و Infinity والسالب ترفض)
      final total = double.tryParse(out[4] ?? '');
      final store = cleanText(out[1], max: TextLimits.store);
      if (store.isEmpty || total == null || !total.isFinite || total <= 0 || total > maxAmount) return null;
      var vat = double.tryParse(out[5] ?? '');
      if (vat != null && (!vat.isFinite || vat < 0 || vat > total)) vat = null;
      // تاريخ خيالي أو في المستقبل ما ناخذه: النموذج يفتح بتاريخ اليوم والمستخدم يعدّله
      var time = DateTime.tryParse(out[3] ?? '')?.toLocal();
      if (time != null && (time.year < minYear || time.isAfter(DateTime.now().add(const Duration(days: 1))))) time = null;
      return InvoiceDraft(store: store, vatNo: cleanOptional(out[2], max: TextLimits.vatNo), date: time, total: total, vat: vat, fromQr: true);
    } catch (_) {
      return null;
    }
  }
}
