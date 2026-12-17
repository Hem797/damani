import 'dart:convert';

import 'package:damani/data/backup.dart';
import 'package:damani/data/reminders.dart';
import 'package:damani/data/store.dart';
import 'package:damani/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Product _p({int daysAgo = 0, int months = 24, double price = 1000, String cat = 'إلكترونيات', String shop = 'متجر', int returnDays = 0}) {
  final d = today.subtract(Duration(days: daysAgo));
  return Product(id: 'p$daysAgo$price', name: 'منتج', store: shop, category: cat, price: price, purchased: d, warrantyMonths: months, addedAt: d, returnDays: returnDays);
}

void main() {
  group('رمز QR الضريبي', () {
    test('يقرأ الفاتورة اللي يولدها التطبيق', () {
      final qr = DemoData.zatcaQr(seller: 'عالم التقنية', vatNo: '310122393500003', time: '2026-11-17T18:42:10Z', total: '1149.00', vat: '149.87');
      final d = DemoData.parseZatcaQr(qr)!;
      expect(d.store, 'عالم التقنية');
      expect(d.vatNo, '310122393500003');
      expect(d.total, 1149.0);
      expect(d.vat, 149.87);
      expect(d.date!.toUtc(), DateTime.utc(2026, 11, 17, 18, 42, 10));
      expect(d.fromQr, isTrue);
    });

    test('يرفض الرموز اللي مو فواتير', () {
      expect(DemoData.parseZatcaQr('https://example.com'), isNull);
      expect(DemoData.parseZatcaQr(''), isNull);
    });
  });

  group('حالة الضمان', () {
    test('ساري / ينتهي قريبًا / منتهي', () {
      expect(_p(daysAgo: 10).status, WarrantyStatus.active);
      expect(_p(daysAgo: 720).status, WarrantyStatus.expiring);
      expect(_p(daysAgo: 800).status, WarrantyStatus.expired);
    });

    test('تاريخ الانتهاء = الشراء + المدة', () {
      final p = Product(id: 'x', name: 'n', store: 's', category: 'أثاث', price: 1, purchased: DateTime(2026, 1, 31), warrantyMonths: 12, addedAt: DateTime(2026));
      expect(p.ends, DateTime(2027, 1, 31));
    });

    test('مهلة الاسترجاع', () {
      expect(_p(daysAgo: 2, returnDays: 7).returnDaysLeft, 5);
      expect(_p(daysAgo: 9, returnDays: 7).returnDaysLeft, isNull);
      expect(_p(daysAgo: 1).returnDaysLeft, isNull);
    });

    test('الضريبة محسوبة من السعر إذا ما كانت موجودة', () {
      expect(_p(price: 115).vatAmount, closeTo(15, 0.001));
    });
  });

  group('صياغة عربية', () {
    test('الأيام', () {
      expect(daysWord(1), 'يوم واحد');
      expect(daysWord(2), 'يومان');
      expect(daysWord(8), '8 أيام');
      expect(daysWord(16), '16 يومًا');
    });
    test('الأشهر والسنوات', () {
      expect(monthsWord(6), '6 أشهر');
      expect(monthsWord(12), 'سنة');
      expect(monthsWord(24), 'سنتان');
      expect(monthsWord(36), '3 سنوات');
    });
  });

  group('المخزن والإحصائيات', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('أول تشغيل يضيف البيانات التجريبية مثل التصميم', () async {
      await store.load();
      expect(store.products, isNotEmpty);
      expect(store.count(WarrantyStatus.expiring), 2);
      expect(store.count(WarrantyStatus.expired), 1);
    });

    test('الإضافة والحذف والحفظ', () async {
      await store.load();
      store.clearAll();
      store.add(_p(daysAgo: 3, price: 500, shop: 'أ'));
      store.add(_p(daysAgo: 4, price: 1500, shop: 'ب', cat: 'أثاث'));
      expect(store.products.length, 2);
      expect(store.underWarrantyValue, 2000);
      expect(store.byStore(store.products).first.name, 'ب');
      final share = store.categoryShare(store.products);
      expect(share.first.$1, 'أثاث');
      expect(share.first.$2, closeTo(0.75, 0.001));

      // نعيد التحميل كأن التطبيق انقفل وانفتح
      await store.load();
      expect(store.products.length, 2);
      store.remove(store.products.first.id);
      expect(store.products.length, 1);
    });

    test('الإشعارات تطلع للضمانات القريبة وتنقرأ', () async {
      await store.load();
      store.resetDemo();
      final warranty = store.notices.where((n) => n.kind == NoticeKind.warranty).toList();
      expect(warranty, isNotEmpty);
      final before = store.unreadCount;
      store.markRead(warranty);
      expect(store.unreadCount, before - warranty.length);
    });

    test('طلب الصيانة يتقدم مرحلة مرحلة', () async {
      await store.load();
      store.resetDemo();
      final p = store.products.first;
      store.addClaim(Claim(id: '123456', productId: p.id, issue: 'لا يعمل', description: '', via: 'واتساب', createdAt: DateTime.now()));
      expect(store.openClaimFor(p.id), isNotNull);
      for (var i = 0; i < 5; i++) {
        store.advanceClaim('123456');
      }
      expect(store.claimById('123456')!.done, isTrue);
      expect(store.openClaimFor(p.id), isNull);
    });
  });

  group('تنبيهات النظام', () {
    test('تذكير قبل الانتهاء بـ 30 و7 ويوم، الساعة 9 الصبح', () {
      final p = Product(id: 'a', name: 'شاشة', store: 'متجر', category: 'إلكترونيات', price: 1, purchased: DateTime(2026, 1, 10), warrantyMonths: 24, addedAt: DateTime(2026, 1, 10), reminders: const [30, 7, 1]);
      final plan = Reminders.plan([p], now: DateTime(2026, 6, 1));
      expect(plan.map((e) => e.$1), [DateTime(2027, 12, 11, 9), DateTime(2028, 1, 3, 9), DateTime(2028, 1, 9, 9)]);
      expect(plan.first.$4, 'a');
    });

    test('ما يجدول تنبيهات فاتت أو لمنتجات منتهية', () {
      final p = Product(id: 'b', name: 'خلاط', store: 'متجر', category: 'أخرى', price: 1, purchased: DateTime(2024, 1, 1), warrantyMonths: 12, addedAt: DateTime(2024, 1, 1));
      expect(Reminders.plan([p], now: DateTime(2026, 6, 1)), isEmpty);
    });

    Product ret(int days, {DateTime? bought}) => Product(id: 'c', name: 'سماعة', store: 'متجر', category: 'إلكترونيات', price: 1, purchased: bought ?? DateTime(2026, 6, 1), warrantyMonths: 12, addedAt: DateTime(2026, 6, 1), returnDays: days, reminders: const []);

    test('الاسترجاع: تنبيه قبل النهاية بيومين، وتنبيه آخر يوم', () {
      // شراء 1 يونيو + 7 أيام: آخر يوم 7 يونيو، والتنبيه الأول 5 يونيو
      final plan = Reminders.plan([ret(7)], now: DateTime(2026, 6, 2));
      expect(plan.map((e) => e.$1), [DateTime(2026, 6, 5, 10), DateTime(2026, 6, 7, 10)]);
      expect(plan.first.$2, contains('باقي يومين'));
      expect(plan.first.$3, contains('متجر'));
    });

    test('الاسترجاع: أي مدة (14 و30 و365 يوم)', () {
      expect(Reminders.plan([ret(14)], now: DateTime(2026, 6, 1)).first.$1, DateTime(2026, 6, 12, 10));
      expect(Reminders.plan([ret(30)], now: DateTime(2026, 6, 1)).first.$1, DateTime(2026, 6, 28, 10));
      expect(Reminders.plan([ret(365, bought: DateTime(2026, 1, 1))], now: DateTime(2026, 6, 1)).first.$1, DateTime(2026, 12, 29, 10));
    });

    test('الاسترجاع: مدة يومين أو أقل = تنبيه آخر يوم بس', () {
      expect(Reminders.plan([ret(2)], now: DateTime(2026, 5, 30)).map((e) => e.$1), [DateTime(2026, 6, 2, 10)]);
      expect(Reminders.plan([ret(1)], now: DateTime(2026, 5, 30)).map((e) => e.$1), [DateTime(2026, 6, 1, 10)]);
    });

    test('الاسترجاع: ما يطلع تنبيه فات وقته، ولا تنبيه لو المدة صفر', () {
      expect(Reminders.plan([ret(7)], now: DateTime(2026, 6, 6)).map((e) => e.$1), [DateTime(2026, 6, 7, 10)]);
      expect(Reminders.plan([ret(7)], now: DateTime(2026, 6, 8)), isEmpty);
      expect(Reminders.plan([ret(0)], now: DateTime(2026, 5, 1)), isEmpty);
    });
  });

  group('النسخة الاحتياطية', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('تصدير ثم استرجاع يرجّع نفس الفواتير وطلبات الضمان', () async {
      await store.load();
      final first = store.products.first;
      store.addClaim(Claim(id: 'c1', productId: first.id, issue: 'ما يشتغل', description: '', via: 'واتساب', createdAt: DateTime(2026, 1, 1)));
      final json = jsonEncode(await Backup.build());
      final count = store.products.length;
      store.clearAll();
      expect(store.products, isEmpty);
      final n = await Backup.restore(json);
      expect(n, count);
      expect(store.byId(first.id)?.name, first.name);
      expect(store.claims.single.issue, 'ما يشتغل');
    });

    test('يرفض ملف مو من ضماني', () async {
      await store.load();
      expect(() => Backup.restore('{"hello":1}'), throwsA(isA<BackupError>()));
      expect(() => Backup.restore('not json'), throwsA(isA<BackupError>()));
    });
  });

  test('ألوان الوضع الليلي تتغير', () {
    AppTheme.build(false);
    final light = AppColors.surface;
    AppTheme.build(true);
    expect(AppColors.surface, isNot(light));
    expect(AppText.body.color, AppColors.textPrimary);
    AppTheme.build(false);
  });

  group('إشعار التجربة', () {
    test('يختار أقرب منتج ضمانه ساري، وبدون منتجات رسالة عامة', () {
      Product p(String id, int monthsAgo, int months) => Product(id: id, name: 'منتج $id', store: 'جرير', category: 'إلكترونيات', price: 100, purchased: DateTime(today.year, today.month - monthsAgo, today.day), warrantyMonths: months, addedAt: today);
      final (title, body, id) = Reminders.testContent([p('a', 1, 24), p('b', 11, 12), p('old', 30, 12)]);
      expect(id, 'b');
      expect(title, contains('منتج b'));
      expect(body, contains('جرير'));
      final (t2, _, id2) = Reminders.testContent(const []);
      expect((t2, id2), ('ضماني', null));
    });
  });
}
