// البيانات على الجوال: سجل خربان ما يوقف التطبيق، والخروج يمسح كل شي، والمحذوف ينحذف مع صوره.
import 'dart:convert';
import 'dart:io';

import 'package:damani/data/bank_sms.dart';
import 'package:damani/data/image_backup.dart';
import 'package:damani/data/store.dart';
import 'package:damani/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_fonts.dart';

Product _p(String id, {String? invoice, String? warranty, String name = 'شاشة'}) =>
    Product(id: id, name: name, store: 'جرير', category: 'إلكترونيات', price: 900, purchased: today, warrantyMonths: 12, addedAt: today, invoiceImage: invoice, warrantyImage: warranty);

Claim _c(String id, String productId, List<String> images) => Claim(id: id, productId: productId, issue: 'عطل', description: '', via: 'واتساب', createdAt: DateTime(2026), images: images);

void main() {
  late Directory tmp, attachments;
  setUpAll(loadAppFonts);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('damani-store-');
    attachments = Directory('${tmp.path}/attachments')..createSync();
    ImageFiles.attachmentsDir = () async => attachments;
    await store.load();
    store.clearAll();
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  File photo(String name) => File('${attachments.path}/$name')..writeAsStringSync('x');
  Set<String> files() => {for (final f in attachments.listSync()) f.path.split('/').last};

  group('سجل خربان على الجوال', () {
    test('فاتورة وحدة خربانة: الباقي ينفتح، والأصل محفوظ، وما ينمسح أي صورة', () async {
      final raw = jsonEncode([_p('a').toJson(), {'id': 'bad', 'name': 5}, 'مو فاتورة', _p('b').toJson()]);
      SharedPreferences.setMockInitialValues({'products': raw, 'claims': '[]', 'expenses': '[]'});
      await store.load();
      expect(store.products.map((p) => p.id), ['a', 'b']);
      expect(store.damaged, isTrue);
      expect((await SharedPreferences.getInstance()).getString('products.bad'), raw);
      photo('1.jpg');
      store.tidyAttachments(attachments);
      expect(files(), {'1.jpg'});
      // حتى بعد ما ينفتح مرة ثانية والقائمة صارت سليمة
      store.add(_p('c'));
      await store.load();
      expect(store.damaged, isTrue);
      expect((await SharedPreferences.getInstance()).getString('products.bad'), raw);
    });

    test('النص كله خربان: التطبيق ينفتح', () async {
      SharedPreferences.setMockInitialValues({'products': '[{"id":', 'claims': '{}', 'expenses': 'null'});
      await store.load();
      expect(store.products, isEmpty);
      expect(store.claims, isEmpty);
      expect(store.expenses, isEmpty);
    });
  });

  group('قيم خيالية', () {
    Product from(Map<String, Object?> change) => Product.fromJson({..._p('x').toJson(), ...change});

    test('التواريخ والأرقام ترجع لحدودها (نفس القواعد)', () {
      expect(from({'purchased': '+275760-09-13T00:00:00.000'}).purchased.year, 2100);
      expect(from({'purchased': '-000400-01-01'}).purchased.year, 2000);
      expect(from({'addedAt': '9999-12-31'}).addedAt.year, 2100);
      expect(from({'warrantyMonths': 999999999}).warrantyMonths, 600);
      expect(from({'warrantyMonths': -5}).warrantyMonths, 0);
      expect(from({'returnDays': 100000}).returnDays, 365);
      expect(from({'price': 1e300}).price, 100000000);
      expect(from({'price': -3}).price, 0);
      expect(from({'price': 100, 'vat': 101}).vat, isNull);
      expect(from({'price': 100, 'vat': 15}).vat, 15);
      expect(from({'name': '\u200F \u202E'}).name, 'بدون اسم');
      expect(Claim.fromJson({..._c('c', 'x', const []).toJson(), 'createdAt': '+200000-01-01'}).createdAt.year, 2100);
      expect(Expense.fromJson({'id': 'e', 'amount': 5, 'merchant': ' ', 'category': 'x', 'date': '+200000-01-01'}).date.year, 2100);
      expect(Expense.fromJson({'id': 'e', 'amount': 5, 'merchant': ' ', 'category': 'x', 'date': '2026-01-01'}).merchant, 'غير معروف');
    });

    testWidgets('الشاشة الرئيسية تنفتح مع تاريخ خيالي ونص إيموجي في الاسم', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'loggedIn': true,
        'userName': 'علي',
        'products': jsonEncode([{..._p('x').toJson(), 'purchased': '+275760-09-13T00:00:00.000', 'warrantyMonths': 999999999, 'name': 'شاشة \u{1F600}'.substring(0, 7)}]),
      });
      await store.load();
      await tester.pumpWidget(const DamaniApp());
      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(store.products.single.daysLeft, greaterThan(0));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });

  group('الخروج', () {
    test('يمسح كل شي: الاسم والإيميل والنسخ الخربانة وأسماء الصور ورسائل البنك والصور', () async {
      SharedPreferences.setMockInitialValues({
        'products': '[{"id":1}]',
        'userName': 'علي',
        'email': 'ali@example.com',
        'ownerUid': 'u1',
        'loggedIn': true,
        'themeMode': 'dark',
        'imageBackup.u1': '{"uploaded":["a.jpg"]}',
        BankInbox.key: '["شراء"]',
      });
      await store.load();
      store.add(_p('a', invoice: photo('a.jpg').path));
      expect(store.touched, {'p:a'});
      await store.wipeDevice();
      store.logout();
      final p = await SharedPreferences.getInstance();
      final left = {for (final k in p.getKeys()) if (!const {'', '[]', 'false'}.contains('${p.get(k)}')) k: p.get(k)};
      expect(left, {'themeMode': 'dark'});
      expect(store.userName, isEmpty);
      expect(store.touched, isEmpty);
      expect(store.damaged, isFalse);
      expect(attachments.existsSync(), isFalse);
      attachments.createSync();
    });

    test('المسح ما ينحسب «حذف فواتير» (وإلا تنحذف من الحساب)، ولو انقطع بالنص يكمل', () async {
      store
        ..setOwner('u1')
        ..login(email: 'ali@example.com', name: 'علي')
        ..add(_p('a'));
      final seen = <(String?, int)>[];
      void watch() => seen.add((store.ownerUid, store.touched.length));
      store.addListener(watch);
      await store.wipeDevice();
      store.removeListener(watch);
      expect(seen, everyElement((null, 0)));

      // تسكّر التطبيق بالنص: العلامة باقية والبيانات باقية
      SharedPreferences.setMockInitialValues({
        'wiping': true,
        'products': jsonEncode([_p('a').toJson()]),
        'ownerUid': 'u1',
        'email': 'ali@example.com',
        'loggedIn': true,
        'touched': <String>['p:a'],
      });
      await store.load();
      expect(store.products, isEmpty);
      expect(store.loggedIn, isFalse);
      expect(store.ownerUid, isNull);
      expect(store.email, isEmpty);
      expect((await SharedPreferences.getInstance()).containsKey('wiping'), isFalse);
    });
  });

  group('صور المحذوف تنحذف', () {
    test('حذف فاتورة يمسح صورها وصور طلباتها، وصور الباقي تبقى', () {
      store
        ..add(_p('a', invoice: photo('a1.jpg').path, warranty: photo('a2.jpg').path))
        ..add(_p('b', invoice: photo('b1.jpg').path))
        ..addClaim(_c('c1', 'a', [photo('c1.jpg').path]));
      store.remove('a');
      expect(files(), {'b1.jpg'});
      store.clearAll();
      expect(files(), isEmpty);
    });

    test('تغيير الصورة يمسح القديمة، وتعديل ثاني ما يمسحها', () {
      store.add(_p('a', invoice: photo('old.jpg').path));
      store.update(store.byId('a')!.copyWith(serial: 'SN'));
      expect(files(), {'old.jpg'});
      store.update(store.byId('a')!.copyWith(invoiceImage: photo('new.jpg').path));
      expect(files(), {'new.jpg'});
    });

    test('استرجاع نسخة يمسح صور الفواتير اللي تبدلت بس', () {
      store
        ..add(_p('a', invoice: photo('a.jpg').path))
        ..add(_p('b', invoice: photo('b.jpg').path));
      store.restoreBackup({
        'products': [_p('b').toJson()..['invoiceImage'] = 'b.jpg'],
      }, (v) => v == null ? null : '${attachments.path}/$v');
      expect(files(), {'b.jpg'});
    });

    test('نسخة فيها شي غلط: بيانات المستخدم وصوره ما تتغير أبد', () {
      store
        ..add(_p('a', invoice: photo('a.jpg').path))
        ..addExpense(Expense(id: 'e1', amount: 5, merchant: 'بنده', category: 'بقالة', date: DateTime(2026)));
      expect(() => store.restoreBackup({
            'products': [_p('z').toJson()],
            'expenses': [{'id': 'e2'}],
          }, (_) => null), throwsA(anything));
      expect(store.products.single.id, 'a');
      expect(store.expenses.single.id, 'e1');
      expect(files(), {'a.jpg'});
    });

    test('عند التشغيل: مسار قديم من الآيفون يتصلّح، والصورة اللي ما لها فاتورة تنمسح', () async {
      photo('a.jpg');
      photo('claim.jpg');
      photo('lost.jpg');
      photo('half.jpg.part');
      store
        ..add(_p('a', invoice: '/var/mobile/OLD-CONTAINER/Documents/attachments/a.jpg', warranty: '/var/mobile/OLD/attachments/gone.jpg'))
        ..addClaim(_c('c1', 'a', ['/var/mobile/OLD/attachments/claim.jpg']));
      store.tidyAttachments(attachments);
      expect(store.byId('a')!.invoiceImage, '${attachments.path}/a.jpg');
      expect(store.claims.single.images, ['${attachments.path}/claim.jpg']);
      expect(files(), {'a.jpg', 'claim.jpg'});
      await store.load(); // التصليح انحفظ
      expect(store.byId('a')!.invoiceImage, '${attachments.path}/a.jpg');
    });
  });

  test('البيانات التجريبية: ما ترجع فوق حساب، ومصاريف الضيف ما تضيع', () {
    store
      ..addExpense(Expense(id: 'e1', amount: 5, merchant: 'بنده', category: 'بقالة', date: DateTime(2026)))
      ..resetDemo();
    expect(store.isDemo, isFalse, reason: 'فيه مصروف حقيقي لازم يرتفع لو سجّل');
    expect(store.expenses.single.id, 'e1');
    store
      ..clearAll()
      ..resetDemo();
    expect(store.isDemo, isTrue);
    store
      ..clearAll()
      ..setOwner('u1')
      ..add(_p('a'))
      ..resetDemo();
    expect(store.products.single.id, 'a');
    store.setOwner(null);
  });
}
