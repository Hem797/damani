// الميزة 1: مدة الاسترجاع الاختيارية في نموذج الفاتورة، وعلم المزايا (كل شي مجاني حاليًا).
import 'package:damani/data/premium.dart';
import 'package:damani/data/rate_limit.dart';
import 'package:damani/data/store.dart';
import 'package:damani/screens/invoice_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

void main() {
  setUpAll(loadAppFonts);

  setUp(() async {
    Limits.resetAll();
    SharedPreferences.setMockInitialValues({});
    await store.load();
    store.clearAll();
  });

  Future<void> openForm(WidgetTester tester) async {
    tester.view.physicalSize = const Size(393, 1600) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: const InvoiceFormScreen(),
      onGenerateRoute: (s) => MaterialPageRoute(builder: (_) => const Scaffold(body: Text('تم'))),
    ));
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextField, 'مثال: شاشة ألعاب 27 بوصة'), 'سماعة');
    await tester.enterText(find.widgetWithText(TextField, 'مثال: عالم التقنية'), 'جرير');
    await tester.enterText(find.widgetWithText(TextField, '0.00'), '499');
    await tester.pump();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.ensureVisible(find.text('حفظ الفاتورة'));
    await tester.tap(find.text('حفظ الفاتورة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('الافتراضي 7 أيام', (tester) async {
    await openForm(tester);
    expect(find.text('مدة الاسترجاع (اختياري)'), findsOneWidget);
    await save(tester);
    expect(store.products.single.returnDays, 7);
  });

  testWidgets('اختيار 14 يوم', (tester) async {
    await openForm(tester);
    await tester.ensureVisible(find.text('14 يومًا'));
    await tester.tap(find.text('14 يومًا'));
    await tester.pump();
    expect(find.textContaining('ننبهك قبل نهايتها بيومين'), findsOneWidget);
    await save(tester);
    expect(store.products.single.returnDays, 14);
  });

  testWidgets('بدون مدة استرجاع', (tester) async {
    await openForm(tester);
    await tester.ensureVisible(find.text('بدون'));
    await tester.tap(find.text('بدون'));
    await tester.pump();
    expect(find.text('بدون تنبيه استرجاع'), findsOneWidget);
    await save(tester);
    expect(store.products.single.returnDays, 0);
  });

  testWidgets('عدد آخر: يرفض الغلط ويقبل 45', (tester) async {
    await openForm(tester);
    await tester.ensureVisible(find.text('عدد آخر'));
    await tester.tap(find.text('عدد آخر'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '400');
    await tester.tap(find.text('تم'));
    await tester.pump();
    expect(find.text('اكتب رقم من 1 إلى 365'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '45');
    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    expect(find.text('45 يومًا'), findsOneWidget);
    await save(tester);
    expect(store.products.single.returnDays, 45);
  });

  testWidgets('الأرقام العربية تنكتب إنجليزي في كل الخانات', (tester) async {
    tester.view.physicalSize = const Size(393, 1600) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: const InvoiceFormScreen(),
      onGenerateRoute: (s) => MaterialPageRoute(builder: (_) => const Scaffold(body: Text('تم'))),
    ));
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextField, 'مثال: شاشة ألعاب 27 بوصة'), 'شاشة ٢٧');
    await tester.enterText(find.widgetWithText(TextField, 'مثال: عالم التقنية'), 'جرير');
    await tester.enterText(find.widgetWithText(TextField, '0.00'), '٤٩٩٫٥');
    await tester.pump();
    expect(find.text('499.5'), findsOneWidget);
    await tester.ensureVisible(find.text('عدد آخر'));
    await tester.tap(find.text('عدد آخر'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '٤٥');
    await tester.tap(find.text('تم'));
    await tester.pumpAndSettle();
    await save(tester);
    final p = store.products.single;
    expect(p.name, 'شاشة 27');
    expect(p.price, 499.5);
    expect(p.returnDays, 45);
  });

  test('المزايا: المجانية ثابتة، والمدفوعة مفتوحة للكل حاليًا', () {
    expect(Feature.saveInvoices.paid, isFalse);
    expect(Feature.returnAlert.paid, isFalse);
    expect([Feature.cloudBackup, Feature.spendingReport, Feature.resalePage, Feature.emailImport].every((f) => f.paid), isTrue);
    expect(Premium.allFree, isTrue);
    expect(Feature.values.every(Premium.canUse), isTrue);
  });
}
