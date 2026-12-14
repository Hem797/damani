// الميزة 3: تقرير المصاريف (شهري/سنوي، حسب الفئة والمتجر، ورسم أعمدة).
import 'package:damani/data/rate_limit.dart';
import 'package:damani/data/store.dart';
import 'package:damani/screens/main_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

Product _p(String id, {required double price, String shop = 'جرير', String cat = 'إلكترونيات', DateTime? on}) =>
    Product(id: id, name: 'منتج $id', store: shop, category: cat, price: price, purchased: on ?? today, warrantyMonths: 12, addedAt: today);

void main() {
  setUpAll(loadAppFonts);

  setUp(() async {
    Limits.resetAll();
    SharedPreferences.setMockInitialValues({});
    await store.load();
    store.clearAll();
  });

  group('الحسبة', () {
    test('حسب الفئة: المجموع والعدد والنسبة، من الأكبر', () {
      store.add(_p('a', price: 1000));
      store.add(_p('b', price: 500));
      store.add(_p('c', price: 2500, cat: 'أثاث'));
      final rows = store.byCategory(store.products);
      expect([for (final r in rows) r.name], ['أثاث', 'إلكترونيات']);
      expect(rows.first.total, 2500);
      expect(rows.last.total, 1500);
      expect(rows.last.count, 2);
      expect(rows.first.share, closeTo(0.625, 1e-9));
      expect(rows.fold(0.0, (s, r) => s + r.share), closeTo(1, 1e-9));
    });

    test('حسب المتجر: كل المتاجر (مو بس أول 3)، والفاضي «غير محدد»', () {
      for (var i = 0; i < 7; i++) {
        store.add(_p('s$i', price: 100.0 * (i + 1), shop: 'متجر $i'));
      }
      store.add(_p('x', price: 50, shop: '  '));
      final rows = store.byStore(store.products);
      expect(rows.length, 8);
      expect(rows.first.name, 'متجر 6');
      expect(rows.last.name, 'غير محدد');
    });

    test('الشهر والسنة منفصلين، ومتوسط الشهر', () {
      final y = today.year - 1;
      store.add(_p('j', price: 1200, on: DateTime(y, 1, 10)));
      store.add(_p('m', price: 600, on: DateTime(y, 3, 2)));
      store.add(_p('n', price: 900, on: DateTime(y + 1 == today.year ? today.year : y, today.month, 1)));
      expect(store.byStore(store.inMonth(y, 1)).single.total, 1200);
      expect(store.totalYear(y), 1800);
      expect(store.monthlyAverage(y), 150); // 1800 ÷ 12
      expect(store.monthlyAverage(today.year), closeTo(900 / today.month, 1e-9));
    });

    test('بدون مشتريات: قائمة فاضية بدون قسمة على صفر', () {
      expect(store.byCategory(const []), isEmpty);
      expect(store.monthlyAverage(today.year - 5), 0);
    });
  });

  group('الشاشة', () {
    Future<void> open(WidgetTester tester, {Size size = const Size(393, 852)}) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: StatsTab()))));
      await tester.pumpAndSettle();
    }

    testWidgets('تعرض المبالغ حسب الفئة والمتجر، و«عرض الكل» يفتح الباقي', (tester) async {
      for (var i = 0; i < 7; i++) {
        store.add(_p('s$i', price: 100.0 * (i + 1), shop: 'متجر $i', cat: i.isEven ? 'إلكترونيات' : 'أثاث'));
      }
      await open(tester, size: const Size(393, 3000));
      expect(find.text('حسب الفئة'), findsOneWidget);
      expect(find.text('حسب المتجر'), findsOneWidget);
      expect(find.text('متوسط الشهر'), findsOneWidget);
      expect(find.textContaining('متجر 6'), findsOneWidget);
      expect(find.textContaining('متجر 0'), findsNothing); // الأصغر مخفي لين «عرض الكل»
      await tester.tap(find.text('عرض الكل (7)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('متجر 0'), findsOneWidget);
      expect(find.text('عرض أقل'), findsOneWidget);
    });

    testWidgets('الضغط على شهر يعرض تقرير الشهر بس', (tester) async {
      store.add(_p('now', price: 700, shop: 'إكسترا'));
      if (today.month > 1) store.add(_p('old', price: 300, shop: 'نون', on: DateTime(today.year, 1, 5)));
      await open(tester, size: const Size(393, 2400));
      await tester.tap(find.text('شهري'));
      await tester.pumpAndSettle();
      expect(find.textContaining('إكسترا'), findsOneWidget);
      expect(find.textContaining('نون'), findsNothing);
    });

    testWidgets('أسماء طويلة على شاشة صغيرة ما تكسر التصميم', (tester) async {
      store.add(_p('l', price: 123456789, shop: 'متجر باسم طويل جدًا جدًا جدًا ما يخلص أبد للتجربة', cat: 'فئة باسم طويل مرة'));
      await open(tester, size: const Size(320, 2400));
      expect(tester.takeException(), isNull);
    });
  });
}
