// تنظيف المدخلات (القاعدة 14) وحماية استرجاع النسخة الاحتياطية من ملف معدّل.
import 'dart:convert';
import 'dart:io';

import 'package:damani/data/backup.dart';
import 'package:damani/data/cloud.dart';
import 'package:damani/data/image_backup.dart';
import 'package:damani/data/store.dart';
import 'package:damani/data/text_clean.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'photo_clean_test.dart' show baseline;

// الرموز المخفية تنبني بأرقامها عشان ما تنحط مخفية داخل الكود.
final rlo = String.fromCharCode(0x202E); // يقلب اتجاه النص
final rli = String.fromCharCode(0x2067);
final pdi = String.fromCharCode(0x2069);
final lrm = String.fromCharCode(0x200E);
final bom = String.fromCharCode(0xFEFF);
final nul = String.fromCharCode(0);
final bell = String.fromCharCode(7);

void main() {
  group('cleanText', () {
    test('يشيل رموز الاتجاه والتحكم المخفية', () {
      expect(cleanText('ab${rlo}cd$lrm$bom'), 'abcd');
      expect(cleanText('$rli$pdi شاشة$nul$bell '), 'شاشة');
      expect(controlAndBidi.hasMatch(cleanText('x$rlo${nul}y')), isFalse);
    });

    test('يشيل المسافات الصفرية ورموز الوسوم المخفية، ويخلي ZWJ/ZWNJ', () {
      final zwsp = String.fromCharCode(0x200B), wj = String.fromCharCode(0x2060), tag = String.fromCharCode(0xE0041);
      final zwj = String.fromCharCode(0x200D), zwnj = String.fromCharCode(0x200C);
      expect(cleanText('a${zwsp}b${wj}c${tag}d'), 'abcd');
      expect(cleanText('a${zwj}b${zwnj}c'), 'a${zwj}b${zwnj}c');
    });

    test('يجمع المسافات والأسطر في مسافة وحدة ويقص الأطراف', () {
      expect(cleanText('  شاشة \n\t ألعاب  '), 'شاشة ألعاب');
    });

    test('يقص على الحد بعدد الحروف بدون ما يكسر حرف عربي أو إيموجي', () {
      expect(cleanText('ب' * 100, max: 80).runes.length, 80);
      final emoji = String.fromCharCode(0x1F4F1); // 📱 (حرفين UTF-16)
      expect(cleanText(emoji * 5, max: 3), emoji * 3);
    });

    test('نص إيموجي لحاله ينشال (كان يوقف الشاشة كلها لما ينرسم)، والإيموجي الكامل يبقى', () {
      final emoji = String.fromCharCode(0x1F4F1);
      for (final half in [emoji.substring(0, 1), emoji.substring(1)]) {
        expect(cleanText('شاشة $half'), 'شاشة');
        expect(cleanMultiline('سطر$half\nثاني'), 'سطر\nثاني');
      }
      expect(cleanText('شاشة $emoji'), 'شاشة $emoji');
    });

    test('حد الاسم بنفس حساب السيرفر: إيموجي ما يتعدى الحد ولا ينكسر', () {
      final emoji = String.fromCharCode(0x1F4F1);
      expect(cleanShort(emoji * 60, max: 60).length, 60);
      expect(cleanShort('a${emoji * 60}', max: 60), 'a${emoji * 29}');
      expect(cleanShort('علي', max: 60), 'علي');
      expect(cleanText(emoji * 60, max: 60).length, 120, reason: 'هذا اللي كان السيرفر يرفضه');
    });

    test('squeeze: مسافات وأسطر متتالية تصير وحدة', () {
      expect(squeeze('a ${'\u00A0' * 900}\t b \r\n \n\u3000\n c'), 'a b\nc');
      expect(squeeze('سطر\nسطر'), 'سطر\nسطر');
    });

    test('null يرجع نص فاضي، والاختياري الفاضي يرجع null', () {
      expect(cleanText(null), '');
      expect(cleanOptional('   '), isNull);
      expect(cleanOptional(' INV-1 '), 'INV-1');
    });
  });

  group('cleanMultiline', () {
    test('يحافظ على السطر الجديد ويشيل الزايد', () {
      expect(cleanMultiline('سطر 1  \r\n\n\n\n  سطر$rlo 2 '), 'سطر 1\n\nسطر 2');
      expect(cleanMultiline('x' * 400).length, TextLimits.description);
    });
  });

  group('البيانات اللي تجي من برا (نسخة احتياطية / سحابة)', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Map<String, dynamic> product({String? image, String name = 'شاشة'}) => {
          'id': 'p1',
          'name': name,
          'store': 'متجر$rlo',
          'category': 'إلكترونيات',
          'price': 100,
          'purchased': '2026-01-01T00:00:00.000',
          'addedAt': '2026-01-01T00:00:00.000',
          'warrantyMonths': 12,
          'invoiceNo': '  ',
          'serial': 'S${nul}N',
          'invoiceImage': image,
        };

    test('Product.fromJson ينظّف النصوص ويقصها', () {
      final p = Product.fromJson(product(name: 'ش' * 200));
      expect(p.name.runes.length, TextLimits.name);
      expect(p.store, 'متجر');
      expect(p.invoiceNo, isNull);
      expect(p.serial, 'SN');
    });

    test('Claim.fromJson ينظّف الوصف', () {
      final c = Claim.fromJson({'id': 'c1', 'productId': 'p1', 'issue': 'عطل', 'description': 'ما يشتغل$rlo\n\n\n\nأبد', 'via': 'واتساب', 'createdAt': '2026-01-01T00:00:00.000'});
      expect(c.description, 'ما يشتغل\n\nأبد');
    });

    test('الاسترجاع يتجاهل مسارات صور مو موجودة داخل الملف (ما يربط ملفات خاصة بالتطبيق)', () async {
      await store.load();
      final file = jsonEncode({
        'app': 'damani',
        'version': 1,
        'user': {'name': 'x$rlo'},
        'products': [product(image: '/data/user/0/sa.edu.qu.damani/shared_prefs/FlutterSharedPreferences.xml')],
        'claims': [
          {'id': 'c1', 'productId': 'p1', 'issue': 'عطل', 'description': '', 'via': 'واتساب', 'createdAt': '2026-01-01T00:00:00.000', 'images': ['../../secret.db', '/etc/hosts']},
        ],
        'files': <String, String>{},
      });
      expect(await Backup.restore(file), 1);
      expect(store.products.single.invoiceImage, isNull);
      expect(store.claims.single.images, isEmpty);
      expect(store.attachmentPaths(), isEmpty);
    });

    test('اسم المستخدم من الملف ينظّف (القاعدة 14)', () async {
      SharedPreferences.setMockInitialValues({});
      await store.load();
      store.setName('');
      final file = jsonEncode({'app': 'damani', 'version': 1, 'user': {'name': 'علي$rlo  العدل'}, 'products': [], 'claims': []});
      await Backup.restore(file);
      expect(store.userName, 'علي العدل');
    });

    test('setName و login ينظّفون ويقصون', () async {
      await store.load();
      store.setName('  ابراهيم$rlo ');
      expect(store.userName, 'ابراهيم');
      store.login(email: '', name: 'ن' * 120);
      expect(store.userName.runes.length, TextLimits.name);
    });
  });

  group('رمز QR معدّل', () {
    String qr({String total = '100', String vat = '15', String seller = 'متجر'}) =>
        DemoData.zatcaQr(seller: seller, vatNo: '310122393500003', time: '2026-11-17T18:42:10Z', total: total, vat: vat);

    test('يرفض المبالغ غير الحقيقية والسالبة والضخمة', () {
      for (final t in ['NaN', 'Infinity', '-5', '0', '1e12']) {
        expect(DemoData.parseZatcaQr(qr(total: t)), isNull, reason: t);
      }
    });

    test('الضريبة الغلط تنشال بدل ما تخرّب الفاتورة', () {
      for (final v in ['NaN', '-1', '500']) {
        final d = DemoData.parseZatcaQr(qr(vat: v))!;
        expect(d.vat, isNull, reason: v);
      }
    });

    test('تاريخ خيالي أو في المستقبل ينشال، والفاتورة تبقى', () {
      String at(String time) => DemoData.zatcaQr(seller: 'متجر', vatNo: '310122393500003', time: time, total: '100', vat: '15');
      for (final t in ['+275760-09-13T00:00:00Z', '9999-01-01T00:00:00Z', '0001-01-01T00:00:00Z', '-000400-01-01']) {
        final d = DemoData.parseZatcaQr(at(t))!;
        expect(d.date, isNull, reason: t);
        expect(d.total, 100);
      }
      expect(DemoData.parseZatcaQr(at('2026-11-17T18:42:10Z'))!.date!.year, 2026);
    });

    test('اسم المتجر من الرمز ينظّف', () {
      expect(DemoData.parseZatcaQr(qr(seller: 'متجر$rlo'))!.store, 'متجر');
      expect(DemoData.parseZatcaQr(qr(seller: '$rlo  ')), isNull);
    });
  });

  group('نسخة احتياطية معدّلة', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Map<String, dynamic> base() => {
          'app': 'damani',
          'version': 1,
          'products': [
            {'id': '1', 'name': 'a', 'store': 'b', 'category': 'c', 'price': 1, 'purchased': '2026-01-01', 'addedAt': '2026-01-01', 'warrantyMonths': 12},
          ],
          'claims': [
            {'id': '2', 'productId': '1', 'issue': 'x', 'description': '', 'via': 'y', 'createdAt': '2026-01-01', 'stage': 1},
          ],
        };

    test('النسخة السليمة تنقبل', () => expect(Backup.validate(base()), isNull));

    test('المصاريف تنفحص مثل الفواتير (كانت تبدّل الفواتير وبعدها توقف بنص الطريق)', () {
      Map<String, dynamic> e([Map<String, Object?> change = const {}]) => {'id': 'e1', 'amount': 5, 'merchant': 'بنده', 'category': 'بقالة', 'date': '2026-01-01', 'source': 'sms', ...change};
      expect(Backup.validate(base()..['expenses'] = [e()]), isNull);
      final bad = <Object?>[
        'x',
        {'a': 1},
        ['x'],
        [null],
        for (final c in <Map<String, Object?>>[
          {'id': null}, {'id': 7}, {'id': 'a/b'}, {'id': 'x' * 65},
          {'amount': null}, {'amount': '5'}, {'amount': 0}, {'amount': -1}, {'amount': 1000001}, {'amount': double.nan}, {'amount': double.infinity},
          {'merchant': null}, {'merchant': 5}, {'merchant': 'x' * 2001}, {'category': 5}, {'source': 5},
          {'date': null}, {'date': 5}, {'date': 'أمس'},
        ])
          [e(c)],
        [e(), e()], // رقم مكرر
      ];
      for (final b in bad) {
        expect(Backup.validate(base()..['expenses'] = b), isNotNull, reason: '$b');
      }
    });

    test('رقم طلب مكرر ينرفض', () {
      final j = base();
      (j['claims'] as List).add(base()['claims'][0]);
      expect(Backup.validate(j), isNotNull);
    });

    test('ملف مو نسختنا أو من إصدار أحدث أو ضخم: رسالة مفهومة', () async {
      Matcher says(String part) => throwsA(isA<BackupError>().having((e) => e.message, 'message', contains(part)));
      await expectLater(Backup.restoreBytes([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]), says('مو نسخة احتياطية')); // صورة
      await expectLater(Backup.restoreBytes(utf8.encode('[1,2]')), says('مو نسخة احتياطية'));
      await expectLater(Backup.restore(jsonEncode(base()..['version'] = '2')), says('مو نسخة احتياطية'));
      await expectLater(Backup.restore(jsonEncode(base()..['version'] = 2)), says('إصدار أحدث'));
      Stream<List<int>> chunks(int n) => Stream.fromIterable([for (var i = 0; i < n; i++) List.filled(100, 65)]);
      expect((await Backup.readLimited(chunks(10), max: 1000)).length, 1000);
      await expectLater(Backup.readLimited(chunks(11), max: 1000), says('كبير'));
    });

    test('موقع التصوير ما يدخل ولا يطلع مع النسخة، وملف مو صورة ما ينكتب', () async {
      final tmp = Directory.systemTemp.createTempSync('damani-backup-');
      addTearDown(() => tmp.deleteSync(recursive: true));
      ImageFiles.attachmentsDir = () async => tmp;
      await store.load();
      final j = base();
      (j['products'] as List)[0]['invoiceImage'] = 'a.jpg';
      (j['products'] as List)[0]['warrantyImage'] = 'prefs.xml';
      j['files'] = {'a.jpg': base64Encode(baseline), 'prefs.xml': base64Encode(utf8.encode('<x/>')), '.hidden': 'QQ=='};
      expect(await Backup.restore(jsonEncode(j)), 1);
      expect([for (final f in tmp.listSync()) f.path.split('/').last], ['a.jpg']);
      expect(latin1.decode(File('${tmp.path}/a.jpg').readAsBytesSync()), isNot(contains('SecretPhone')));
      expect(store.products.single.warrantyImage, isNull);
      // صورة انحفظت من نسخة قديمة من التطبيق (فيها الموقع): تطلع نظيفة
      File('${tmp.path}/a.jpg').writeAsBytesSync(baseline);
      final out = await Backup.build();
      expect(latin1.decode(base64Decode((out['files'] as Map)['a.jpg'] as String)), isNot(contains('SecretPhone')));
    });

    test('ترفض: أرقام فيها / أو طويلة، مراحل برا الحدود، مبالغ غلط، أنواع غلط، صور مو نصوص', () {
      final bad = <void Function(Map<String, dynamic>)>[
        (j) => (j['products'] as List)[0]['id'] = 'a/b',
        (j) => (j['products'] as List)[0]['id'] = 'x' * 65,
        (j) => (j['products'] as List)[0]['price'] = -1,
        (j) => (j['products'] as List)[0]['price'] = '100',
        (j) => (j['products'] as List)[0]['warrantyMonths'] = 1.5,
        (j) => (j['products'] as List)[0]['reminders'] = ['x'],
        (j) => (j['claims'] as List)[0]['stage'] = -1,
        (j) => (j['claims'] as List)[0]['stage'] = 99,
        (j) => (j['claims'] as List)[0]['images'] = [1, 2],
        (j) => j['files'] = {'a.jpg': 5},
        (j) => j['products'] = [base()['products'][0], base()['products'][0]], // رقم مكرر
      ];
      for (var i = 0; i < bad.length; i++) {
        final j = base();
        bad[i](j);
        expect(Backup.validate(j), isNotNull, reason: 'حالة $i');
      }
    });

    test('ملف معدّل يرجع رسالة مفهومة وما يغيّر البيانات', () async {
      await store.load();
      final before = store.products.length;
      final j = base();
      (j['claims'] as List)[0]['stage'] = -1;
      await expectLater(Backup.restore(jsonEncode(j)), throwsA(isA<BackupError>()));
      final k = base()..['files'] = {'a.jpg': '%%%not-base64%%%'};
      await expectLater(Backup.restore(jsonEncode(k)), throwsA(isA<BackupError>()));
      expect(store.products.length, before);
    });

    test('رقم طلب قصير ما يكسر عرض الطلب', () {
      final c = Claim(id: '7', productId: '1', issue: 'x', description: '', via: 'y', createdAt: DateTime(2026, 3));
      expect(c.number, 'DM-2603-7');
    });
  });

  // ما فيه SQL في التطبيق (Firestore)، بس نفس الفكرة: نص المستخدم ما يصير جزء من مسار ولا أمر.
  group('الحقن (SQL / NoSQL / مسارات)', () {
    test('أرقام المستندات بنمط ثابت: أي رمز أو مسار ينرفض', () {
      for (final id in ["1' OR '1'='1", '1; DROP TABLE users', '../users/bob', 'a/b', r'$where', r'{"$ne":null}', '', 'x' * 65]) {
        expect(Cloud.validId(id), isFalse, reason: id);
      }
      expect(Cloud.validId('1733990000123'), isTrue);
    });

    test('نص فيه أوامر ينحفظ كنص عادي (ما ينقص ولا ينفّذ)', () {
      const evil = "'; DROP TABLE users; --";
      expect(cleanText(evil), evil);
      expect(cleanText('<script>alert(1)</script>'), '<script>alert(1)</script>'); // يتعرض كنص، Flutter ما يشغّل HTML
    });

    test('ولا حقل من النسخة الاحتياطية يصير مسار في السحابة', () {
      final j = {'id': '1', 'name': 'x', 'invoiceImage': '../../etc/passwd', 'images': ['/a'], 'updatedAt': 'fake'};
      expect(Cloud.toCloud(j).keys, unorderedEquals(['id', 'name']));
    });
  });

  group('الأرقام العربية تتحول لإنجليزي', () {
    TextEditingValue type(TextInputFormatter f, String t) => f.formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length)));

    test('العربية والفارسية والفاصلة العشرية', () {
      expect(toLatinDigits('٠١٢٣٤٥٦٧٨٩'), '0123456789');
      expect(toLatinDigits('۰۱۲۳۴۵۶۷۸۹'), '0123456789');
      expect(toLatinDigits('١٬٢٣٤٫٥٠'), '1,234.50');
      expect(toLatinDigits('شاشة ٢٧ بوصة'), 'شاشة 27 بوصة');
      expect(toLatinDigits('بدون أرقام'), 'بدون أرقام');
    });

    test('خانة النص: يحوّل الأرقام ويخلي الباقي', () {
      final v = type(const LatinDigitsFormatter(), 'INV-٢٦-١١٨');
      expect(v.text, 'INV-26-118');
      expect(v.selection.baseOffset, v.text.length);
    });

    test('خانة المبلغ: أرقام ونقطة وحدة بس', () {
      expect(type(const DecimalDigitsFormatter(), '٤٩٩٫٥').text, '499.5');
      expect(type(const DecimalDigitsFormatter(), '١٬١٤٩').text, '1149');
      expect(type(const DecimalDigitsFormatter(), '12.3.4ر.س').text, '12.34');
    });

    test('خانة الأيام: أرقام بس', () {
      expect(type(const IntDigitsFormatter(), '٤٥ يوم').text, '45');
    });
  });
}
