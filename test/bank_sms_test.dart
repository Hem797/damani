// رسائل البنوك: القراءة والتصنيف (أمثلة بأشكال رسائل البنوك السعودية، والأرقام وهمية).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show instantiateImageCodec;

import 'package:damani/data/auto_sms.dart';
import 'package:damani/data/bank_sms.dart';
import 'package:damani/data/store.dart';
import 'package:damani/screens/expenses_screen.dart';
import 'package:damani/screens/sms_setup_screen.dart';
import 'package:damani/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

final at = DateTime(2026, 12, 14, 10, 30);

(BankPurchase?, SmsSkip?) p(String s) => BankSms.parse(s, received: at);

void main() {
  group('رسائل شراء', () {
    final cases = <String, (double, String, DateTime)>{
      // نمط الراجحي
      'شراء عبر نقاط البيع\nبطاقة: مدى ***1234\nمبلغ: SAR 45.50\nلدى: BINDAWOOD\nفي: 26-12-14 10:22': (45.5, 'BINDAWOOD', DateTime(2026, 12, 14, 10, 22)),
      // نمط الأهلي (شراء إنترنت، «من:» = التاجر)
      'شراء إنترنت\nبطاقة ائتمانية: 4321*\nمن: AMAZON SA\nمبلغ: 199.00 SAR\nفي: 14/12/26 09:15': (199, 'AMAZON SA', DateTime(2026, 12, 14, 9, 15)),
      // إنجليزي
      'Purchase\nCard: *5678\nAmount: SAR 1,250.00\nAt: JARIR BOOKSTORE\nDate: 2026-12-13 21:40': (1250, 'JARIR BOOKSTORE', DateTime(2026, 12, 13, 21, 40)),
      // سطر واحد (الإنماء)
      'عملية شراء بمبلغ 120.00 ريال من بطاقة مدى *1234 لدى HERFY في 2026/12/12 13:05 الرصيد 3400.00': (120, 'HERFY', DateTime(2026, 12, 12, 13, 5)),
      // STC Pay
      'تم الدفع بمبلغ 25.00 ريال لـ HUNGERSTATION': (25, 'HUNGERSTATION', at),
      // Apple Pay بالأرقام العربية
      'شراء أبل باي\nالمبلغ: ٨٥٫٧٥ ر.س\nالتاجر: صيدلية النهدي\nالتاريخ: ١٤-١٢-٢٠٢٦': (85.75, 'صيدلية النهدي', DateTime(2026, 12, 14, 10, 30)),
      // عملة أجنبية مع المقابل بالريال
      'Online Purchase\nAmount: USD 10.00 (SAR 37.65)\nMerchant: NETFLIX.COM\nCard *9999': (37.65, 'NETFLIX.COM', at),
      // أشكال حقيقية من مستخدم (أرقام البطاقة وهمية): «بـSR» و«لـ» وعلامة اتجاه مخفية قبل التاريخ
      'شراء انترنت بـSR 13 \nعبر1111;مدى-ابل باي\nمن2222\nلـOFD\n\u061C14/12/26 07:56': (13, 'OFD', DateTime(2026, 12, 14, 7, 56)),
      '   شراء PoS\nعبر:3333;مدى-ابل باي\nبـSAR 40\nلـTAMWEENAT\n\u061C11/12/26 20:07   ': (40, 'TAMWEENAT', DateTime(2026, 12, 11, 20, 7)),
      'شراء إنترنت\nبطاقة فيزا\nمبلغ 119.00 SAR\nلدى muvi cinema Co\n2026-12-14 08:51': (119, 'muvi cinema Co', DateTime(2026, 12, 14, 8, 51)),
      // سداد فاتورة
      'سداد فاتورة\nالجهة: شركة الاتصالات السعودية STC\nالمبلغ: 230 ريال': (230, 'شركة الاتصالات السعودية STC', at),
    };
    for (final e in cases.entries) {
      test(e.value.$2, () {
        final (r, skip) = p(e.key);
        expect(skip, isNull, reason: e.key);
        expect(r!.amount, e.value.$1);
        expect(r.merchant, e.value.$2);
        expect(r.date, e.value.$3);
      });
    }
  });

  group('رسائل تنتجاهل', () {
    final skips = <String, SmsSkip>{
      'رمز التحقق: 482910 لعملية شراء بمبلغ 300 ريال لدى NOON. لا تشاركه مع أحد': SmsSkip.otpOrTransfer,
      'حوالة واردة بمبلغ 500 ريال من محمد': SmsSkip.otpOrTransfer,
      'تحويل داخلي بمبلغ 1000 SAR': SmsSkip.otpOrTransfer,
      'إيداع راتب 9000 ريال': SmsSkip.otpOrTransfer,
      'استرداد مبلغ 45 ريال من BINDAWOOD': SmsSkip.otpOrTransfer,
      'عملية شراء مرفوضة - رصيد غير كاف - مبلغ 99 ريال': SmsSkip.otpOrTransfer,
      'سحب نقدي من صراف ATM بمبلغ 200 ريال': SmsSkip.otpOrTransfer,
      'عزيزي العميل، تم تحديث بياناتك': SmsSkip.notPurchase,
      'شراء لدى STARBUCKS': SmsSkip.noAmount,
      'Purchase at AMAZON.COM Amount: USD 20.00': SmsSkip.foreignCurrency,
    };
    for (final e in skips.entries) {
      test(e.key, () => expect(p(e.key), (null, e.value)));
    }
  });

  group('الخصوصية والأمان', () {
    test('اسم المحل ما فيه رقم بطاقة ولا رصيد', () {
      final (r, _) = p('شراء\nمبلغ: 50 ريال\nلدى: SHOP 4567891234 الرصيد 12000');
      expect(r!.merchant, isNot(contains('4567891234')));
      expect(r.merchant, isNot(contains('12000')));
    });

    test('رموز الاتجاه المخفية تنشال', () {
      final (r, _) = p('شراء\nمبلغ: 50 ريال\nلدى: EVIL\u202Egnp.exe');
      expect(r!.merchant, isNot(contains('\u202E')));
    });

    test('مبالغ غير منطقية تنرفض', () {
      expect(p('شراء\nمبلغ: 0 ريال\nلدى: X').$2, SmsSkip.noAmount);
      expect(p('شراء\nمبلغ: 99999999 ريال\nلدى: X').$2, SmsSkip.noAmount);
    });

    test('«من المحل» بسطر لحاله هو اسم المحل، و«من حساب» لا', () {
      String? m(String t) => p(t).$1?.merchant;
      expect(m('شراء عبر نقاط البيع\nبطاقة 2222 مدى\nبـ 112.50 ريال\nمن PANDA MARKET'), 'PANDA MARKET');
      expect(m('شراء\nمبلغ 20 SAR\nمن حساب 1111\nلدى: CAFE'), 'CAFE');
      expect(m('شراء\nمبلغ 20 SAR\nمن بطاقتك الائتمانية'), Expense.unknownMerchant);
    });

    test('بدون اسم محل: «غير معروف»', () {
      expect(p('شراء عبر نقاط البيع بمبلغ 30 ريال').$1!.merchant, 'غير معروف');
    });

    test('تاريخ بعيد أو في المستقبل يتجاهل ويستخدم وقت الوصول', () {
      expect(p('شراء\nمبلغ: 10 ريال\nلدى: X\nفي: 2019-01-01').$1!.date, DateTime(2026, 12, 14, 10, 30));
      expect(p('شراء\nمبلغ: 10 ريال\nلدى: X\nفي: 2027-05-01').$1!.date, DateTime(2026, 12, 14, 10, 30));
    });

    test('رسالة فيها مئات المسافات كانت تعلّق التطبيق: تخلص بسرعة', () {
      for (final sp in [' ', '\n', '\r\n', '\u00A0', '\u3000', ' \n', '\t']) {
        for (final head in ['شراء مبلغ', 'شراء SAR', 'شراء 12', 'شراء\nلدى', 'شراء\nمن:', 'Purchase amount:']) {
          final sw = Stopwatch()..start();
          p('$head${sp * (3900 ~/ sp.length)}x');
          expect(sw.elapsedMilliseconds, lessThan(400), reason: '$head U+${sp.codeUnitAt(0).toRadixString(16)}');
        }
      }
      // ورسالة سليمة بمسافات كثيرة تنقرا
      final (r, _) = p('شراء\n\n\nمبلغ:   \u00A0  SAR    45.50\n\n   لدى:    BINDAWOOD');
      expect((r!.amount, r.merchant), (45.5, 'BINDAWOOD'));
    });

    test('رسالة ضخمة ما تعلّق', () {
      final sw = Stopwatch()..start();
      BankSms.parse('شراء ${'9' * 50000} ريال', received: at);
      BankSms.parse('شراء ${'1,' * 3000}', received: at);
      expect(sw.elapsed, lessThan(const Duration(seconds: 1)));
    });

    test('صندوق الرسائل المؤقت: JSON غلط أو أنواع غلط ما تكسر شي، والطول محدود', () {
      expect(BankInbox.decode(null), isEmpty);
      expect(BankInbox.decode('{oops'), isEmpty);
      expect(BankInbox.decode('{"a":1}'), isEmpty);
      expect(BankInbox.decode('["a", 5, null, "", {"t":5}, {"at":1}]'), [('a', null)]);
      expect(BankInbox.decode('["${'x' * 5000}"]').single.$1.length, BankSms.maxLength);
      expect(BankInbox.decode('[${List.filled(80, '"m"').join(',')}]').length, BankInbox.maxPending);
    });

    test('وقت الوصول ينقرا، والوقت الغلط أو من المستقبل ينترك، والرسائل اللي وصلت وإحنا نقرا ما تضيع', () {
      final t = DateTime(2026, 12, 1, 9).millisecondsSinceEpoch;
      expect(BankInbox.decode('[{"t":"a","at":$t}]'), [('a', DateTime(2026, 12, 1, 9))]);
      for (final bad in ['"x"', '-5', '0', '1.5', '${DateTime(2099).millisecondsSinceEpoch}', 'null']) {
        expect(BankInbox.decode('[{"t":"a","at":$bad}]'), [('a', null)], reason: bad);
      }
      expect(BankInbox.rest('[{"t":"a","at":$t},5,"b",{"t":"c","at":$t}]', 1), '["b",{"t":"c","at":$t}]');
      expect(BankInbox.rest('["a"]', 1), isNull);
      expect(BankInbox.rest(null, 0), isNull);
    });
  });

  group('التصنيف', () {
    final cases = {
      'BINDAWOOD': 'بقالة',
      'TAMWEENAT': 'بقالة',
      'OFD': 'مطاعم وقهوة',
      'muvi cinema Co': 'ترفيه',
      'بنده': 'بقالة',
      'Panda Retail Co': 'بقالة',
      'التميمي للأسواق': 'بقالة',
      'HERFY': 'مطاعم وقهوة',
      'HUNGERSTATION': 'مطاعم وقهوة',
      'STARBUCKS RIYADH': 'مطاعم وقهوة',
      'SASCO 123': 'وقود وسيارة',
      'محطة الدريس': 'وقود وسيارة',
      'AMAZON SA': 'تسوق',
      'JARIR BOOKSTORE': 'تسوق',
      'صيدلية النهدي': 'صحة',
      'NETFLIX.COM': 'فواتير واشتراكات',
      'شركة الاتصالات السعودية STC': 'فواتير واشتراكات',
      'UBER TRIP': 'سفر ومواصلات',
      'VOX CINEMAS': 'ترفيه',
      'محل أبو فهد': 'أخرى',
      'مكتب القانون': 'أخرى', // «نون» داخل كلمة
      'محطة بنزين الشمال': 'وقود وسيارة', // «زين» داخل «بنزين» ما تصير اتصالات
      'مطعم السلام': 'مطاعم وقهوة',
      'ملابس جاهزة': 'أخرى',
      'غير معروف': 'أخرى',
    };
    for (final e in cases.entries) {
      test('${e.key} ← ${e.value}', () => expect(ExpenseCategorizer.categorize(e.key), e.value));
    }

    test('كلمة إنجليزية قصيرة ما تطابق نص داخل كلمة ثانية', () {
      expect(ExpenseCategorizer.categorize('STCHOLDING'), 'أخرى'); // stc لازم تكون كلمة كاملة
      expect(ExpenseCategorizer.categorize('BOLTON STORE'), 'أخرى');
    });

    test('يتذكر تصنيف المستخدم لنفس المحل (آخر مرة)', () {
      final history = [
        Expense(id: '1', amount: 10, merchant: 'محل أبو فهد', category: 'بقالة', date: DateTime(2026, 12, 1)),
        Expense(id: '2', amount: 10, merchant: 'محل ابو فهد', category: 'مطاعم وقهوة', date: DateTime(2026, 12, 5)),
      ];
      expect(ExpenseCategorizer.categorize('محل أبو فهد', history: history), 'مطاعم وقهوة');
      expect(ExpenseCategorizer.categorize('BINDAWOOD', history: [Expense(id: '3', amount: 5, merchant: 'bindawood', category: 'تسوق', date: DateTime(2026, 12, 1))]), 'تسوق');
    });
  });

  test('Expense: JSON ذهاب وإياب، وتصنيف غريب يصير «أخرى»', () {
    final e = Expense(id: 'e1', amount: 45.5, merchant: 'BINDAWOOD', category: 'بقالة', date: DateTime(2026, 12, 14, 10, 22));
    final back = Expense.fromJson(e.toJson());
    expect((back.id, back.amount, back.merchant, back.category, back.date, back.source), (e.id, e.amount, e.merchant, e.category, e.date, 'sms'));
    expect(Expense.fromJson({...e.toJson(), 'category': 'hack'}).category, 'أخرى');
    expect(e.toJson().keys, unorderedEquals(['id', 'amount', 'merchant', 'category', 'date', 'source']));
  });

  group('الحفظ', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await store.load();
      store.clearAll();
    });

    test('رسالة شراء تنسجل وتتصنف، ونفس الرسالة مرتين ما تتكرر، والتعديل يتذكره المحل', () async {
      const sms = 'شراء عبر نقاط البيع\nبطاقة: مدى ***1234\nمبلغ: SAR 45.50\nلدى: محل أبو فهد\nفي: 26-12-14 10:22';
      final (e, _) = store.addFromSms(sms, received: at);
      expect(e!.category, 'أخرى');
      expect(store.addFromSms(sms, received: at).$2, SmsSkip.duplicate);
      store.updateExpense(e.copyWith(category: 'بقالة'));
      final (e2, _) = store.addFromSms(sms.replaceAll('45.50', '12'), received: at);
      expect(e2!.category, 'بقالة'); // تذكّر
      expect(store.expenses.length, 2);
      // ما ينحفظ نص الرسالة ولا رقم البطاقة
      final saved = (await SharedPreferences.getInstance()).getString('expenses')!;
      expect(saved, isNot(contains('1234')));
      expect(saved, isNot(contains('نقاط البيع')));
    });

    test('صندوق الرسائل: يسجّل وينمسح، والرسائل اللي ما تنفع تتعد', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(BankInbox.key, jsonEncode(['شراء\nمبلغ: 30 ريال\nلدى: HERFY', 'رمز التحقق 1234', 'شراء\nمبلغ: 99 ريال\nلدى: SASCO']));
      expect(await store.processBankInbox(), (2, 1));
      expect(prefs.getString(BankInbox.key), isNull);
      expect({for (final e in store.expenses) e.merchant: e.category}, {'HERFY': 'مطاعم وقهوة', 'SASCO': 'وقود وسيارة'});
      expect(await store.processBankInbox(), (0, 0));
    });

    test('الخروج يمسح رسائل البنك اللي ما انقرت (ما تروح للحساب الجاي)', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(BankInbox.key, jsonEncode(['شراء\nمبلغ: 30 ريال\nلدى: HERFY\nبطاقة: 1111']));
      store.addExpense(Expense(id: 'e1', amount: 10, merchant: 'X', category: 'بقالة', date: DateTime(2026, 12, 1)));
      await store.wipeDevice();
      expect(prefs.getString(BankInbox.key), isNull);
      expect(store.expenses, isEmpty);
      expect(await store.processBankInbox(), (0, 0));
    });

    test('النسخة الاحتياطية فيها المصاريف وترجع', () {
      store.addExpense(Expense(id: 'e1', amount: 10, merchant: 'X', category: 'بقالة', date: DateTime(2026, 12, 1)));
      final b = store.backupData();
      store.clearAll();
      expect(store.expenses, isEmpty);
      store.restoreBackup(b, (p) => p as String?);
      expect(store.expenses.single.merchant, 'X');
    });
  });

  group('الشاشة', () {
    setUpAll(loadAppFonts);
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await store.load();
      store.clearAll();
    });

    Future<void> open(WidgetTester tester, Widget w) async {
      tester.view.physicalSize = const Size(393, 1600) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: AppTheme.build(false), home: Directionality(textDirection: TextDirection.rtl, child: w)));
      await tester.pump();
    }

    testWidgets('لصق رسالة يسجّلها، وتغيير التصنيف ينحفظ', (tester) async {
      await open(tester, const ExpensesScreen());
      expect(find.text('سجّلها تلقائيًا'), findsOneWidget);
      await tester.tap(find.text('الصق رسالة البنك'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'شراء\nمبلغ: 45.50 SAR\nلدى: BINDAWOOD');
      await tester.pump();
      await tester.tap(find.text('سجّلها'));
      await tester.pumpAndSettle();
      expect(store.expenses.single.category, 'بقالة');
      expect(find.text('BINDAWOOD'), findsOneWidget);

      await tester.tap(find.text('BINDAWOOD'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('مطاعم وقهوة').last);
      await tester.pump();
      await tester.ensureVisible(find.text('حفظ'));
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(store.expenses.single.category, 'مطاعم وقهوة');
    });

    testWidgets('رسالة رمز تحقق ما تنسجل وتطلع رسالة واضحة', (tester) async {
      await open(tester, const ExpensesScreen());
      await tester.tap(find.text('الصق رسالة البنك'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'رمز التحقق: 123456 لعملية شراء بمبلغ 300 ريال');
      await tester.pump();
      await tester.tap(find.text('سجّلها'));
      await tester.pumpAndSettle();
      expect(store.expenses, isEmpty);
      expect(find.text(smsSkipText(SmsSkip.otpOrTransfer)), findsOneWidget);
    });

    testWidgets('إضافة يدوية بمبلغ عربي، ومبلغ غلط ينرفض', (tester) async {
      await open(tester, const ExpensesScreen());
      await tester.tap(find.text('يدوي'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('حفظ'));
      await tester.tap(find.text('حفظ'));
      await tester.pump();
      expect(find.text('اكتب مبلغ صحيح'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'بقالة الحي');
      await tester.enterText(find.byType(TextField).at(1), '٢٥٫٥');
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect((store.expenses.single.amount, store.expenses.single.source), (25.5, 'manual'));
    });

    List<String> images(WidgetTester tester) => [
          for (final i in tester.widgetList<Image>(find.byType(Image)))
            switch (i.image) { ResizeImage r => (r.imageProvider as AssetImage).assetName, final other => (other as AssetImage).assetName },
        ];

    for (final en in [false, true]) {
      testWidgets('دليل الآيفون (${en ? 'إنجليزي' : 'عربي'}): صفحة لكل ضغطة من أول خطوة لآخرها، بصورتها', (tester) async {
        await open(tester, const SmsSetupScreen(ios: true));
        if (en) await tester.tap(find.text('English'));
        await tester.pumpAndSettle();
        final steps = en ? SmsSetupScreen.iosStepsEn : SmsSetupScreen.iosStepsAr;
        expect(find.text(en ? 'Open Shortcuts' : 'افتح «الاختصارات»'), findsNWidgets(2), reason: 'العنوان والزر');
        for (final (i, s) in steps.indexed) {
          expect(find.text(en ? 'Step ${i + 1} of ${steps.length}' : 'الخطوة ${i + 1} من ${steps.length}'), findsOneWidget);
          expect(find.text(s.title), findsWidgets, reason: s.title);
          expect(images(tester), [s.image]);
          if (i < steps.length - 1) {
            await tester.tap(find.text(en ? 'Next' : 'التالي'));
            await tester.pumpAndSettle();
          }
        }
        expect(find.textContaining(en ? 'card number' : 'رقم البطاقة'), findsOneWidget);
        // يرجع لورا، ويبدّل اللغة وهو في نفس الخطوة: الشرح والصورة يتبدلون مع بعض
        await tester.tap(find.text(en ? 'Back' : 'السابق'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(en ? 'عربي' : 'English'));
        await tester.pumpAndSettle();
        expect(images(tester), [(en ? SmsSetupScreen.iosStepsAr : SmsSetupScreen.iosStepsEn)[steps.length - 2].image]);
        await tester.tap(find.text(en ? 'التالي' : 'Next'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(en ? 'تم' : 'Done')); // يرجّع الدليل لأول صفحة للمرة الجاية
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    test('كل صور الدليل موجودة وواضحة (1080) وصغيرة، ومقاسها مطابق للمكتوب', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      expect(SmsSetupScreen.iosStepsEn.length, SmsSetupScreen.iosStepsAr.length);
      for (final (list, dir) in [(SmsSetupScreen.iosStepsAr, 'assets/guide/'), (SmsSetupScreen.iosStepsEn, 'assets/guide/en/')]) {
        for (final s in list) {
          expect(s.image, startsWith('${dir}ios_'));
          final bytes = File(s.image).readAsBytesSync();
          expect(bytes.length, lessThan(60 * 1024), reason: s.image);
          final img = (await (await instantiateImageCodec(bytes)).getNextFrame()).image;
          expect((img.width, img.height), (s.w.toInt(), s.h.toInt()), reason: s.image);
          expect(img.width, 1080);
        }
      }
      final used = {for (final s in [...SmsSetupScreen.iosStepsAr, ...SmsSetupScreen.iosStepsEn]) s.image};
      final files = Directory('assets/guide').listSync(recursive: true).whereType<File>().map((f) => f.path).where((f) => !f.endsWith('.DS_Store')).toSet();
      expect(files, used, reason: 'ولا صورة قديمة زايدة داخل التطبيق');
    });

    group('أندرويد', () {
      late List<String> calls;
      late String answer;
      late bool declared, granted;
      setUp(() {
        calls = [];
        answer = 'granted';
        declared = true;
        granted = false;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('damani/sms'), (c) async {
          calls.add(c.method);
          switch (c.method) {
            case 'supported':
              return declared;
            case 'granted':
              return granted;
            case 'request':
              granted = answer == 'granted';
              return answer;
            case 'openSettings':
              return true;
          }
          return null;
        });
      });
      tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('damani/sms'), null));

      testWidgets('الإفصاح يطلع قبل إذن النظام، والرفض أو الإغلاق ما يطلب الإذن', (tester) async {
        await open(tester, const SmsSetupScreen(ios: false));
        await tester.pumpAndSettle();
        expect(find.text('مطفي'), findsOneWidget);
        for (final close in [
          () async => tester.tap(find.text('لا، شكرًا')),
          () async => tester.tapAt(const Offset(10, 10)),
        ]) {
          await tester.tap(find.text('تشغيل'));
          await tester.pumpAndSettle();
          // شرط Google Play: وش ينقرا، وليش، وحتى والتطبيق مقفل
          expect(find.textContaining('رسائل SMS الجديدة'), findsOneWidget);
          expect(find.textContaining('حتى لو التطبيق مقفل'), findsOneWidget);
          await close();
          await tester.pumpAndSettle();
          expect(calls, isNot(contains('request')));
          expect(store.autoSms, isFalse);
        }
        await tester.tap(find.text('تشغيل'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('موافق'));
        await tester.pumpAndSettle();
        expect(calls.where((c) => c == 'request').length, 1);
        expect(store.autoSms, isTrue);
        expect(find.text('شغّال'), findsOneWidget);
        expect((await SharedPreferences.getInstance()).getBool(BankInbox.autoKey), isTrue);

        await tester.tap(find.text('إيقاف'));
        await tester.pumpAndSettle();
        expect(store.autoSms, isFalse);
        expect(find.text('مطفي'), findsOneWidget);
      });

      testWidgets('رفض الإذن يبقيه مطفي، ولو الجوال مانعه يطلع الحل', (tester) async {
        answer = 'denied';
        await open(tester, const SmsSetupScreen(ios: false));
        await tester.pumpAndSettle();
        Future<void> turnOn() async {
          await tester.tap(find.text('تشغيل'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('موافق'));
          await tester.pumpAndSettle();
        }

        await turnOn();
        expect(store.autoSms, isFalse);
        expect(find.text('افتح الإعدادات'), findsNothing);
        answer = 'blocked';
        await turnOn();
        expect(store.autoSms, isFalse);
        expect(find.textContaining('الإعدادات المقيّدة'), findsOneWidget);
        await tester.tap(find.text('افتح الإعدادات'));
        expect(calls.last, 'openSettings');
      });

      testWidgets('نسخة بدون الإذن: ما فيها زر تشغيل، والمشاركة موجودة، والإنجليزي كامل', (tester) async {
        declared = false;
        await open(tester, const SmsSetupScreen(ios: false));
        await tester.pumpAndSettle();
        expect(find.text('تشغيل'), findsNothing);
        expect(find.textContaining('مشاركة'), findsWidgets);
        await tester.tap(find.text('English'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Share'), findsWidgets);
        expect(find.textContaining('Damani can’t read your messages'), findsOneWidget);
        expect(Directionality.of(tester.element(find.byType(ListView))), TextDirection.ltr);
      });

      test('الإذن انسحب من إعدادات الجوال: يبان مطفي، والخروج من الحساب يطفيه', () async {
        await AutoSms.enable();
        expect(await AutoSms.active(), isTrue);
        granted = false;
        expect(await AutoSms.active(), isFalse);
        expect(store.autoSms, isTrue);
        await store.wipeDevice();
        expect(store.autoSms, isFalse);
        expect((await SharedPreferences.getInstance()).containsKey(BankInbox.autoKey), isFalse);
      });
    });
  });
}
