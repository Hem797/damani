// الميزة 5: استيراد فواتير المتاجر من الإيميل — التحليل والأمان، وما فيه حفظ تلقائي.
import 'package:damani/data/email_import.dart';
import 'package:damani/data/rate_limit.dart';
import 'package:damani/data/store.dart';
import 'package:damani/screens/email_import_screen.dart';
import 'package:damani/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

EmailMessage _m(String from, String subject, String body, {String id = 'm1', DateTime? date}) => EmailMessage(id: id, from: from, subject: subject, body: body, date: date ?? DateTime(2026, 11, 20));

final amazon = _m('"Amazon.sa" <auto-confirm@amazon.sa>', 'Your Amazon.sa order of "Sony WH-1000XM5 Headphones" has been dispatched',
    '<html><head><style>.x{color:red}</style></head><body><p>Order #403-1234567-7654321</p><table><tr><td>Item Subtotal:</td><td>SAR 1,249.00</td></tr><tr><td>Grand Total:</td><td>SAR 1,299.00</td></tr></table></body></html>',
    id: 'a1');
final noon = _m('noon <no-reply@noon.com>', 'تم تأكيد طلبك', 'شكرًا لتسوقك من نون\nرقم الطلب: NSAE40012345678\nالمنتج: سامسونج جالكسي S24\nالإجمالي ٣٬٤٩٩٫٠٠ ر.س', id: 'n1');
final jarir = _m('Jarir Bookstore <orders@mail.jarir.com>', 'Your Jarir order confirmation', 'Order Number: JR-88123456\nProduct: iPad Air 11\nOrder Total: 2,799.00 SR', id: 'j1');
final extra = _m('eXtra <noreply@extra.com>', 'فاتورة طلبك من إكسترا', 'رقم الفاتورة 7700112233\nالمبلغ الإجمالي: 1,899 ريال', id: 'e1');

void main() {
  group('التحليل', () {
    test('أمازون: الاسم من العنوان، والإجمالي الكلي مو المجموع الفرعي، ورقم الطلب', () {
      final r = EmailInvoiceParser.parse(amazon)!;
      expect(r.store, 'أمازون');
      expect(r.name, 'Sony WH-1000XM5 Headphones');
      expect(r.total, 1299);
      expect(r.orderNo, '403-1234567-7654321');
      expect(r.date, DateTime(2026, 11, 20));
    });

    test('نون بالعربي والأرقام العربية', () {
      final r = EmailInvoiceParser.parse(noon)!;
      expect(r.store, 'نون');
      expect(r.total, 3499);
      expect(r.orderNo, 'NSAE40012345678');
      expect(r.name, 'سامسونج جالكسي S24');
    });

    test('جرير (نطاق فرعي) وإكسترا', () {
      final j = EmailInvoiceParser.parse(jarir)!;
      expect((j.store, j.total, j.orderNo, j.name), ('جرير', 2799.0, 'JR-88123456', 'iPad Air 11'));
      final e = EmailInvoiceParser.parse(extra)!;
      expect((e.store, e.total, e.orderNo), ('إكسترا', 1899.0, '7700112233'));
    });

    test('المسودة تعبّي نموذج الفاتورة', () {
      final d = EmailInvoiceParser.parse(amazon)!.toDraft();
      expect((d.store, d.total, d.name, d.invoiceNo, d.date), ('أمازون', 1299.0, 'Sony WH-1000XM5 Headphones', '403-1234567-7654321', DateTime(2026, 11, 20)));
      expect(d.fromQr, isFalse);
    });
  });

  group('الأمان', () {
    test('مرسل مزيّف ما ينقبل (لازم النطاق نفسه)', () {
      for (final from in ['x@noon.com.evil.io', 'noon.com@evil.io', 'x@evilnoon.com', 'x@amazon.sa-offers.com', 'Noon <x@gmail.com>', 'no address']) {
        expect(EmailInvoiceParser.storeOf(from), isNull, reason: from);
        expect(EmailInvoiceParser.parse(_m(from, 'Order', 'Grand Total: SAR 100')), isNull, reason: from);
      }
      expect(EmailInvoiceParser.storeOf('a@deals.noon.com'), 'نون');
    });

    test('المرسل يكتب إيميل المتجر في خانة الاسم: ما ينقبل', () {
      for (final from in ['"orders@noon.com" <x@evil.com>', 'orders@noon.com <x@evil.com>', '<a@noon.com> <x@evil.com>', 'a@noon.com, x@evil.com', 'x@evil.com a@noon.com', 'a@noon.com@evil.com', '<a@noon.com> x@evil.com']) {
        expect(EmailInvoiceParser.storeOf(from), isNull, reason: from);
      }
      expect(EmailInvoiceParser.storeOf('"x@evil.com" <a@noon.com>'), 'نون');
      expect(EmailInvoiceParser.storeOf(' a@noon.com '), 'نون');
    });

    test('نص إيموجي مكتوب كرمز HTML، وتاريخ خيالي: ما يوقفون التطبيق', () {
      expect(EmailInvoiceParser.htmlToText('a&#55357;b&#57344;&#1114112;'), isNot(matches(RegExp('[\uD800-\uDFFF]'))));
      final r = EmailInvoiceParser.parse(_m('a@noon.com', 'order', 'Grand Total: SAR 10', date: DateTime.utc(275760, 9, 13)))!;
      expect(r.date.year, 2100);
    });

    test('إيميل مصمم يعلّق التطبيق (مسافات أو وسوم ناقصة بالآلاف): يخلص بسرعة', () {
      String fill(String s) => s * (EmailInvoiceParser.maxBody ~/ s.length);
      final bodies = {
        for (final s in ['\u00A0', '\u3000', '\n\u00A0', '<br', '<', '<a', '<script>', '<style><head>', '<script', 'unsubscribe ', 'total ', 'order no ', '\nitem ', '1,', '&#']) ...{
          'order $s': 'order total ${fill(s)}x',
          'item $s': 'order SAR 5\nitem${fill(s)}x',
        },
      };
      for (final b in bodies.entries) {
        final sw = Stopwatch()..start();
        EmailInvoiceParser.parse(_m('a@noon.com', 'order', b.value));
        expect(sw.elapsedMilliseconds, lessThan(700), reason: b.key);
      }
    });

    test('إيميل مقصوص داخل <style>: ما ينقرا كنص، و<header> مو <head>', () {
      expect(EmailInvoiceParser.htmlToText('<b>Total</b><style>.x{color:red} p{'), 'Total');
      expect(EmailInvoiceParser.htmlToText('<header>Order 12345</header><p>Total SAR 5</p>'), 'Order 12345 \nTotal SAR 5'.replaceAll(' \n', ' '));
    });

    test('إيميلات تسويق أو بدون مبلغ تنتجاهل', () {
      expect(EmailInvoiceParser.parse(_m('a@noon.com', 'عروض الجمعة البيضاء!', 'خصم يصل 70% على 999 ر.س unsubscribe')), isNull);
      expect(EmailInvoiceParser.parse(_m('a@amazon.sa', 'Your order has shipped', 'Track your package')), isNull);
      expect(EmailInvoiceParser.parse(_m('a@amazon.sa', 'Hello', 'Welcome to Amazon')), isNull);
    });

    test('مبالغ غير منطقية تنرفض', () {
      expect(EmailInvoiceParser.parse(_m('a@noon.com', 'order', 'Grand Total: SAR 0')), isNull);
      expect(EmailInvoiceParser.parse(_m('a@noon.com', 'order', 'Grand Total: SAR 99999999999')), isNull);
    });

    test('HTML: السكربتات والتنسيقات تنشال، ورموز الاتجاه المخفية تنظف', () {
      final t = EmailInvoiceParser.htmlToText('<script>alert(1)</script><b>Total</b>&nbsp;<i>SAR</i> 50<style>p{}</style>\u202E');
      expect(t, isNot(contains('alert')));
      expect(t, isNot(contains('<')));
      expect(t, isNot(contains('\u202E')));
      expect(t, contains('Total SAR 50'));
    });

    test('اسم طويل أو فيه رموز تحكم ينظف وينقص', () {
      final r = EmailInvoiceParser.parse(_m('a@amazon.sa', 'Your Amazon.sa order of "${'x' * 110}\u200F"', 'Grand Total: SAR 10'))!;
      expect(r.name!.length, lessThanOrEqualTo(80));
      expect(r.name, isNot(contains('\u200F')));
    });

    test('إيميل ضخم ما يعلّق (نقرا أول جزء بس)', () {
      final sw = Stopwatch()..start();
      EmailInvoiceParser.parse(_m('a@noon.com', 'order', '<td>${'9' * 500000}</td>' * 3));
      expect(sw.elapsed, lessThan(const Duration(seconds: 2)));
    });

    test('استعلام Gmail محصور في المتاجر', () {
      final q = EmailInvoiceParser.gmailQuery;
      expect(q, startsWith('from:('));
      for (final d in ['noon.com', 'amazon.sa', 'jarir.com', 'extra.com']) {
        expect(q, contains(d));
      }
      expect(GmailConfig.scope, endsWith('gmail.readonly'));
    });
  });

  group('التكرار', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await store.load();
      store.clearAll();
    });

    test('نفس الطلب مرتين يطلع مرة، والفاتورة المحفوظة من قبل ما تطلع', () {
      final again = _m(amazon.from, 'Delivered: "Sony WH-1000XM5 Headphones"', amazon.body, id: 'a2');
      expect(EmailInvoiceParser.parseAll([amazon, again, noon]).length, 2);
      store.add(Product(id: 'p1', name: 'سماعة', store: 'أمازون', category: 'إلكترونيات', price: 1299, purchased: today, warrantyMonths: 12, addedAt: today, invoiceNo: '403-1234567-7654321'));
      final left = EmailInvoiceParser.parseAll([amazon, noon], existing: store.products);
      expect([for (final r in left) r.store], ['نون']);
    });
  });

  group('الشاشة', () {
    setUpAll(loadAppFonts);
    setUp(() async {
      Limits.resetAll();
      SharedPreferences.setMockInitialValues({});
      await store.load();
      store.clearAll();
    });

    Future<void> open(WidgetTester tester, EmailSource src) async {
      tester.view.physicalSize = const Size(393, 2400) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: AppTheme.build(false), home: Directionality(textDirection: TextDirection.rtl, child: EmailImportScreen(source: src, gmailReady: true))));
      await tester.pump();
    }

    testWidgets('البحث يعرض الفواتير وما يحفظ شي لحاله، والحفظ بعد المراجعة بس', (tester) async {
      await open(tester, _FakeSource([amazon, noon, jarir, extra, _m('a@noon.com', 'عروض', 'خصم يصل 50%', id: 'x')]));
      await tester.tap(find.text('اربط Gmail وابحث'));
      await tester.pumpAndSettle();
      expect(find.text('راجع واحفظ'), findsNWidgets(4));
      expect(store.products, isEmpty); // ولا وحدة انحفظت

      await tester.tap(find.text('راجع واحفظ').first);
      await tester.pumpAndSettle();
      expect(find.text('Sony WH-1000XM5 Headphones'), findsOneWidget); // النموذج معبّى
      expect(store.products, isEmpty);
      await tester.ensureVisible(find.text('حفظ الفاتورة'));
      await tester.tap(find.text('حفظ الفاتورة'));
      await tester.pumpAndSettle();
      expect(store.products.single.name, 'Sony WH-1000XM5 Headphones');
      expect(store.products.single.invoiceNo, '403-1234567-7654321');
      expect(find.text('انحفظت'), findsOneWidget);
      expect(find.text('راجع واحفظ'), findsNWidgets(3));
    });

    testWidgets('تجاهل يشيلها من القائمة', (tester) async {
      await open(tester, _FakeSource([noon]));
      await tester.tap(find.text('اربط Gmail وابحث'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تجاهل'));
      await tester.pump();
      expect(find.text('راجع واحفظ'), findsNothing);
    });

    testWidgets('الصق نص الإيميل يشتغل بدون Gmail', (tester) async {
      tester.view.physicalSize = const Size(393, 2400) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: AppTheme.build(false), home: const Directionality(textDirection: TextDirection.rtl, child: EmailImportScreen(gmailReady: false))));
      await tester.pump();
      expect(find.text('ربط Gmail (قريبًا)'), findsOneWidget);
      await tester.tap(find.text('الصق نص إيميل الفاتورة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('جرير'));
      await tester.enterText(find.byType(TextField), 'Order Number: JR-55500011\nProduct: MacBook Air\nOrder Total: 4,599.00 SR');
      await tester.pump();
      await tester.tap(find.text('ابحث عن الفاتورة'));
      await tester.pumpAndSettle();
      expect(find.text('MacBook Air'), findsOneWidget);
      expect(store.products, isEmpty);
    });

    testWidgets('حد للبحث (5 مرات في 10 دقايق)', (tester) async {
      final src = _FakeSource([]);
      await open(tester, src);
      for (var i = 0; i < 7; i++) {
        await tester.tap(find.text('اربط Gmail وابحث'));
        await tester.pumpAndSettle(const Duration(seconds: 3));
      }
      expect(src.calls, 5);
    });
  });
}

class _FakeSource implements EmailSource {
  _FakeSource(this.emails);
  final List<EmailMessage> emails;
  int calls = 0;
  @override
  Future<List<EmailMessage>> fetch() async {
    calls++;
    return emails;
  }
}
