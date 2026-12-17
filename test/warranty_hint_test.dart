// من رسالة البنك إلى ضمان: شراء كبير من محل أجهزة أو أثاث يطلع معه «تبي تحفظ ضمانها؟»، ومرة وحدة بس.
import 'package:damani/data/store.dart';
import 'package:damani/data/warranty_hint.dart';
import 'package:damani/main.dart';
import 'package:damani/screens/invoice_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

Expense _e(String merchant, double amount, {String id = '100', int daysAgo = 0, String source = 'sms'}) =>
    Expense(id: id, amount: amount, merchant: merchant, category: 'تسوق', date: DateTime.now().subtract(Duration(days: daysAgo)), source: source);

void main() {
  setUpAll(loadAppFonts);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
    store
      ..removeSamples()
      ..login(email: '', name: 'علي');
  });

  test('محلات الأجهزة والأثاث بمبلغ كبير بس', () {
    for (final m in ['JARIR BOOKSTORE', 'مكتبة جرير', 'eXtra Stores', 'اكسترا', 'IKEA RIYADH', 'ساكو', 'AMAZON SA', 'نون', 'Apple Store', 'معرض الأثاث الحديث', 'شركة المنيع']) {
      expect(WarrantyHint.worth(_e(m, 2400)), isTrue, reason: m);
    }
    expect(WarrantyHint.worth(_e('JARIR BOOKSTORE', 60)), isFalse, reason: 'قرطاسية');
    for (final m in ['PANDA', 'البيك', 'ZARA', 'ALDREES', Expense.unknownMerchant]) {
      expect(WarrantyHint.worth(_e(m, 2400)), isFalse, reason: m);
    }
    expect(WarrantyHint.worth(_e('جرير', 2400, source: 'manual')), isFalse);
  });

  test('الأحدث أول، والقديم ما يطلع، و«لا شكرًا» تنحفظ', () async {
    store
      ..addExpense(_e('جرير', 2400, id: '1', daysAgo: 3))
      ..addExpense(_e('اكسترا', 900, id: '2', daysAgo: 1))
      ..addExpense(_e('ايكيا', 3000, id: '3', daysAgo: 40));
    expect(store.warrantyHint?.id, '2');
    store.dismissHint('2');
    expect(store.warrantyHint?.id, '1');
    store.dismissHint('1');
    expect(store.warrantyHint, isNull);
    await store.load();
    expect(store.warrantyHint, isNull);
  });

  test('لو فاتورتها محفوظة من قبل (نفس المبلغ والتاريخ) ما يسأل', () {
    store.addExpense(_e('جرير', 2400));
    expect(store.warrantyHint, isNotNull);
    store.add(Product(id: '5', name: 'لابتوب', store: 'جرير', category: 'إلكترونيات', price: 2400, purchased: today, warrantyMonths: 24, addedAt: today));
    expect(store.warrantyHint, isNull);
  });

  test('الخروج من الحساب يمسح اللي تجاهله', () async {
    store.addExpense(_e('جرير', 2400));
    store.dismissHint('100');
    await store.wipeDevice();
    expect((await SharedPreferences.getInstance()).getStringList('hintsDone'), isNull);
  });

  Future<void> home(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DamaniApp());
    await tester.pump(const Duration(seconds: 3));
    navigatorKey.currentState!.pushNamedAndRemoveUntil(Routes.home, (_) => false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
  }

  testWidgets('الرئيسية تسأله، والزر يفتح الفاتورة معبّاة، وبعد الحفظ ما يسأل مرة ثانية', (tester) async {
    store.addExpense(_e('جرير', 2400));
    await home(tester);
    expect(find.textContaining('جرير'), findsOneWidget);
    await tester.tap(find.text('احفظ ضمانها'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    final draft = tester.widget<InvoiceFormScreen>(find.byType(InvoiceFormScreen)).draft!;
    expect((draft.store, draft.total, draft.expenseId), ('جرير', 2400, '100'));
    // عدّل المبلغ: ما عاد يطابق الرسالة، ومع كذا ما يرجع يسأل
    await tester.enterText(find.widgetWithText(TextField, '2400.00'), '2300');
    final name = find.byWidgetPredicate((w) => w is TextField && (w.decoration?.hintText ?? '').contains('شاشة ألعاب'));
    await tester.scrollUntilVisible(name, 200, scrollable: find.byType(Scrollable).first);
    await tester.enterText(name, 'لابتوب');
    await tester.tap(find.text('حفظ الفاتورة'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(store.products.single.price, 2300);
    expect(store.warrantyHint, isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('«لا شكرًا» تخفي السؤال', (tester) async {
    store.addExpense(_e('جرير', 2400));
    await home(tester);
    await tester.tap(find.text('لا شكرًا'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('احفظ ضمانها'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
