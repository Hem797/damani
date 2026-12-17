// الميزة 4: «اعرضه للبيع» — صورة نظيفة بدون بيانات شخصية.
import 'package:damani/data/rate_limit.dart';
import 'package:damani/data/share_card.dart';
import 'package:damani/data/store.dart';
import 'package:damani/screens/resale_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

const _secrets = ['INV-99812', '300011122200003', 'SN-ABC-7731', '/attachments/1733990000123.jpg', 'علي الأحمد', 'ali@example.com'];

Product _p({int warrantyMonths = 24, int daysAgo = 100}) => Product(
      id: 'r1',
      name: 'آيفون 15 برو',
      store: 'جرير',
      category: 'إلكترونيات',
      price: 4599,
      purchased: today.subtract(Duration(days: daysAgo)),
      warrantyMonths: warrantyMonths,
      addedAt: today,
      invoiceNo: 'INV-99812',
      vatNo: '300011122200003',
      serial: 'SN-ABC-7731',
      invoiceImage: '/attachments/1733990000123.jpg',
    );

void main() {
  setUpAll(loadAppFonts);

  setUp(() async {
    Limits.resetAll();
    SharedPreferences.setMockInitialValues({});
    await store.load();
    store.clearAll();
    store.login(email: 'ali@example.com', name: 'علي الأحمد');
    store.add(_p());
  });

  group('النص', () {
    test('فيه الاسم والمتجر والتاريخ والسعر والضمان، وما فيه أي بيانات شخصية', () {
      final t = ResaleInfo(_p(), askingPrice: 3200, note: 'نظيف').text;
      for (final w in ['آيفون 15 برو', 'جرير', fmtDate(_p().purchased), '4,599', '3,200', 'نظيف', 'ضمان']) {
        expect(t, contains(w));
      }
      for (final s in _secrets) {
        expect(t, isNot(contains(s)));
      }
    });

    test('إخفاء سعر الشراء', () {
      expect(ResaleInfo(_p(), showPaid: false).text, isNot(contains('4,599')));
    });

    test('الضمان المتبقي بالأشهر أو الأيام أو منتهي', () {
      expect(ResaleInfo(_p(warrantyMonths: 24, daysAgo: 100)).warrantyLeft, startsWith('باقي'));
      expect(ResaleInfo(_p(warrantyMonths: 24, daysAgo: 100)).warrantyLeft, contains('شهر'));
      expect(ResaleInfo(_p(warrantyMonths: 1, daysAgo: 20)).warrantyLeft, 'باقي ${daysWord(_p(warrantyMonths: 1, daysAgo: 20).daysLeft)} ضمان');
      final gone = ResaleInfo(_p(warrantyMonths: 1, daysAgo: 400));
      expect(gone.warrantyLeft, 'الضمان منتهي');
      expect(gone.text, isNot(contains('لين')));
    });
  });

  group('الشاشة', () {
    Future<void> open(WidgetTester tester, {Size size = const Size(393, 1400)}) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const MaterialApp(home: Directionality(textDirection: TextDirection.rtl, child: ResaleScreen(productId: 'r1'))));
      await tester.pumpAndSettle();
    }

    Iterable<String> cardTexts(WidgetTester tester) => tester
        .widgetList<Text>(find.descendant(of: find.byType(ResaleCard), matching: find.byType(Text)))
        .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '');

    testWidgets('البطاقة فيها المعلومات المطلوبة بس', (tester) async {
      await open(tester);
      final all = cardTexts(tester).join(' | ');
      for (final w in ['آيفون 15 برو', 'جرير', 'تاريخ الشراء', 'سعر الشراء', 'ضمان']) {
        expect(all, contains(w));
      }
      for (final s in _secrets) {
        expect(all, isNot(contains(s)));
      }
      expect(find.descendant(of: find.byType(ResaleCard), matching: find.byType(Image)), findsNothing); // ولا صورة الفاتورة
    });

    testWidgets('سعر البيع والملاحظة يظهرون، والأرقام العربية تتحول', (tester) async {
      await open(tester);
      await tester.enterText(find.widgetWithText(TextField, 'مثال: 650'), '٣٢٠٠');
      await tester.enterText(find.widgetWithText(TextField, 'مثال: نظيف ومعه كرتونه'), 'نظيف\u202E ومعه كرتونه');
      await tester.pump();
      final all = cardTexts(tester).join(' | ');
      expect(all, contains('3,200 ر.س'));
      expect(all, contains('نظيف ومعه كرتونه'));
      expect(all, isNot(contains('\u202E')));
      await tester.tap(find.text('إظهار سعر الشراء'));
      await tester.pump();
      expect(cardTexts(tester).join(' | '), isNot(contains('سعر الشراء')));
    });

    testWidgets('سعر غير منطقي ما ينعرض', (tester) async {
      await open(tester);
      await tester.enterText(find.widgetWithText(TextField, 'مثال: 650'), '99999999');
      await tester.pump();
      expect(cardTexts(tester).join(' | '), isNot(contains('99,999,999')));
    });

    testWidgets('البطاقة تتحول لصورة PNG', (tester) async {
      await open(tester);
      final key = (tester.widget<RepaintBoundary>(find.ancestor(of: find.byType(ResaleCard), matching: find.byType(RepaintBoundary)).first).key)! as GlobalKey;
      final png = await tester.runAsync(() => ShareCard.capture(key));
      expect(png, isNotNull);
      expect(png!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    });

    testWidgets('اسم طويل على شاشة صغيرة ما يكسر', (tester) async {
      store.update(_p().copyWith(name: 'اسم منتج طويل جدًا جدًا جدًا جدًا جدًا جدًا جدًا ما يخلص', store: 'متجر باسم طويل مرة مرة مرة مرة'));
      await open(tester, size: const Size(320, 1400));
      expect(tester.takeException(), isNull);
    });
  });
}
