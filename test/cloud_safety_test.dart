// الفحص الأمني الثاني (2026-12-15): المزامنة ما تضيّع تعديل، ولا ترجّع محذوف، ولا تخلط حسابين، ومستند خربان ما يوقفها.
import 'dart:async';
import 'dart:io';

import 'package:damani/data/cloud.dart';
import 'package:damani/data/image_backup.dart';
import 'package:damani/data/rate_limit.dart';
import 'package:damani/data/store.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_cloud.dart';

Product _p(String id, String name, {double price = 500, String? invoice}) =>
    Product(id: id, name: name, store: 'متجر', category: 'إلكترونيات', price: price, purchased: today, warrantyMonths: 12, addedAt: today, invoiceImage: invoice);

Claim _c(String id, String productId, {List<String> images = const []}) =>
    Claim(id: id, productId: productId, issue: 'عطل', description: '', via: 'واتساب', createdAt: DateTime(2026, 5), images: images);

Expense _e(String id, double amount) => Expense(id: id, amount: amount, merchant: 'بنده', category: 'بقالة', date: DateTime(2026, 5, 1));

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 1400));

void main() {
  late TestDb db;
  late SpyUser user;
  late MockFirebaseAuth auth;
  late FakeImageStorage storage;
  late Directory tmp, attachments;
  final cloud = Cloud.instance;

  /// يسكّر التطبيق ويفتحه من جديد: الذاكرة تروح، والمحفوظ على الجوال يبقى.
  Future<void> restart() async {
    await store.load();
    cloud.attach(auth, db, images: storage);
    await cloud.pull();
  }

  Future<Object?> remoteName(String id) async => (await db.read('users/u1/products/$id'))?['name'];
  Future<void> remote(String col, Map<String, dynamic> j) => db.doc('users/u1/$col/${j['id']}').set({...j}..removeWhere((k, _) => const {'invoiceImage', 'warrantyImage', 'images'}.contains(k)));

  File image(String name) => File('${attachments.path}/$name')..writeAsBytesSync(List.filled(500, 7));

  setUp(() async {
    Limits.resetAll();
    SharedPreferences.setMockInitialValues({});
    await store.load();
    store.clearAll();
    tmp = Directory.systemTemp.createTempSync('damani-safe-');
    attachments = Directory('${tmp.path}/attachments')..createSync();
    ImageFiles.attachmentsDir = () async => attachments;
    db = TestDb();
    storage = FakeImageStorage();
    user = SpyUser();
    auth = MockFirebaseAuth(mockUser: user);
    cloud.attach(auth, db, images: storage);
  });

  tearDown(() async {
    db.offline = false;
    await cloud.signOut();
    tmp.deleteSync(recursive: true);
  });

  group('تعديل بدون نت ثم تسكير التطبيق', () {
    test('تعديل المستخدم هو اللي يمشي، مو النسخة القديمة من السحابة', () async {
      await cloud.signIn('ali@example.com', 'secret123');
      store.add(_p('n1', 'شاشة'));
      await cloud.saveNow();
      db.offline = true;
      store.update(_p('n1', 'شاشة 27 بوصة'));
      await _settle();
      db.offline = false;
      await restart();
      expect(store.byId('n1')?.name, 'شاشة 27 بوصة');
      expect(await remoteName('n1'), 'شاشة 27 بوصة');
    });

    test('الفاتورة والطلب والمصروف المحذوفة ما ترجع، وتنحذف من السحابة', () async {
      await cloud.signIn('ali@example.com', 'secret123');
      store
        ..add(_p('n1', 'شاشة'))
        ..add(_p('n2', 'مكيف'))
        ..addClaim(_c('c1', 'n1'))
        ..addExpense(_e('e1', 25));
      await cloud.saveNow();
      db.offline = true;
      store
        ..remove('n1')
        ..removeExpense('e1');
      await _settle();
      db.offline = false;
      await restart();
      expect(store.products.map((p) => p.id), ['n2']);
      expect(store.claims, isEmpty);
      expect(store.expenses, isEmpty);
      expect(await db.ids('users/u1/products'), {'n2'});
      expect(await db.ids('users/u1/claims'), isEmpty);
      expect(await db.ids('users/u1/expenses'), isEmpty);
    });

    test('حالة الطلب وتصنيف المصروف والاسم', () async {
      await cloud.signIn('ali@example.com', 'secret123');
      store
        ..add(_p('n1', 'شاشة'))
        ..addClaim(_c('c1', 'n1'))
        ..addExpense(_e('e1', 25));
      await cloud.saveNow();
      db.offline = true;
      store
        ..advanceClaim('c1')
        ..updateExpense(Expense(id: 'e1', amount: 25, merchant: 'بنده', category: 'تسوق', date: DateTime(2026, 5, 1)))
        ..setName('أبو سعد');
      final stage = store.claims.single.stage;
      await _settle();
      db.offline = false;
      await restart();
      expect(store.claims.single.stage, stage);
      expect(store.expenses.single.category, 'تسوق');
      expect(store.userName, 'أبو سعد');
      expect((await db.read('users/u1'))?['name'], 'أبو سعد');
      expect((await db.read('users/u1/claims/c1'))?['stage'], stage);
    });

    test('بعد ما يتأكد السيرفر، تعديل الجوال الثاني ينزل عادي', () async {
      await cloud.signIn('ali@example.com', 'secret123');
      store.add(_p('n1', 'شاشة'));
      await cloud.saveNow();
      await remote('products', _p('n1', 'من الجوال الثاني').toJson());
      await restart();
      expect(store.byId('n1')?.name, 'من الجوال الثاني');
    });
  });

  group('محذوف من جوال ثاني', () {
    Set<String> here() => {for (final p in store.products) p.id};

    setUp(() async {
      await cloud.signIn('ali@example.com', 'secret123');
      store
        ..add(_p('a', 'شاشة'))
        ..add(_p('b', 'مكيف'))
        ..addClaim(_c('c1', 'a'))
        ..addExpense(_e('e1', 5));
      await cloud.saveNow();
    });

    test('ينحذف من هذا الجوال بعد، وما يرجع للسحابة', () async {
      for (final d in ['products/a', 'claims/c1', 'expenses/e1']) {
        await db.doc('users/u1/$d').delete();
      }
      await restart();
      await cloud.saveNow();
      expect(here(), {'b'});
      expect(store.claims, isEmpty);
      expect(store.expenses, isEmpty);
      expect(await db.ids('users/u1/products'), {'b'});
      expect(await db.ids('users/u1/claims'), isEmpty);
    });

    test('بس اللي تعدّل أو انضاف هنا بدون نت يبقى ويرتفع', () async {
      db.offline = true;
      store
        ..update(_p('a', 'شاشة 27'))
        ..add(_p('new', 'فرن'));
      await store.load();
      db.offline = false;
      for (final d in ['a', 'b']) {
        await db.doc('users/u1/products/$d').delete();
      }
      await restart();
      expect(here(), {'a', 'new'});
      expect(await remoteName('a'), 'شاشة 27');
      expect(await remoteName('new'), 'فرن');
    });

    test('مستندها في السحابة خربان (مو محذوف): نسخة الجوال تبقى', () async {
      await db.doc('users/u1/products/a').set({'id': 'a', 'name': 5});
      await restart();
      expect(here(), {'a', 'b'});
    });

    test('فاتورة أرقامها ما تنقبل (الضريبة أكبر من السعر): ما تضيع، وترتفع بعد ما تتصلّح', () async {
      store.add(Product(id: 'odd', name: 'كيبل', store: 'متجر', category: 'إلكترونيات', price: 10, vat: 15, purchased: today, warrantyMonths: 0, addedAt: today));
      await cloud.saveNow();
      expect(await remoteName('odd'), isNull);
      await restart();
      expect(here(), {'a', 'b', 'odd'});
      await cloud.saveNow();
      expect(await remoteName('odd'), 'كيبل');
    });

    test('حذف الحساب وقف في آخر خطوة: بيانات الجوال تبقى وترجع ترتفع', () async {
      user.deleteError = FirebaseAuthException(code: 'network-request-failed');
      await expectLater(cloud.deleteAccount('secret123'), throwsA(isA<FirebaseAuthException>()));
      expect(await db.ids('users/u1/products'), isEmpty);
      await restart();
      expect(here(), {'a', 'b'});
      expect(store.claims.length + store.expenses.length, 2);
      expect(await db.ids('users/u1/products'), {'a', 'b'});
      expect(await db.ids('users/u1/claims'), {'c1'});
    });
  });

  test('فتح التطبيق بدون نت ثم إضافة فاتورة: ما يكتب القديم فوق تعديلات الجوال الثاني', () async {
    await cloud.signIn('ali@example.com', 'secret123');
    store
      ..add(_p('n1', 'شاشة'))
      ..add(_p('n2', 'مكيف'));
    await cloud.saveNow();

    db.offline = true;
    await restart(); // انفتح بدون نت: ما نزل شي
    db.offline = false;
    await remote('products', _p('n1', 'من الجوال الثاني').toJson());

    store.add(_p('n3', 'غسالة'));
    await cloud.saveNow();
    expect(await remoteName('n1'), 'من الجوال الثاني');
    expect(store.byId('n1')?.name, 'من الجوال الثاني');
    expect(await remoteName('n3'), 'غسالة');
  });

  test('تعديل وقت ما التطبيق ينزّل بيانات الحساب ما يضيع', () async {
    await cloud.signIn('ali@example.com', 'secret123');
    store.add(_p('n1', 'شاشة'));
    await cloud.saveNow();
    final gate = Completer<void>();
    db.gate = gate.future;
    final pulling = cloud.pull();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    store.update(_p('n1', 'شاشة معدّلة'));
    gate.complete();
    db.gate = null;
    await pulling;
    await cloud.saveNow();
    expect(store.byId('n1')?.name, 'شاشة معدّلة');
    expect(await remoteName('n1'), 'شاشة معدّلة');
  });

  test('الخروج وقت التنزيل: بيانات الحساب ما ترجع على الجوال، ولا تختلط مع الحساب الجاي', () async {
    await cloud.signIn('ali@example.com', 'secret123');
    store.add(_p('n1', 'فاتورة علي'));
    await cloud.saveNow();
    final gate = Completer<void>();
    db.gate = gate.future;
    final pulling = cloud.pull();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await cloud.signOut();
    await store.wipeDevice();
    gate.complete();
    db.gate = null;
    await pulling;
    expect(store.products, isEmpty);

    auth.mockUser = SpyUser(uid: 'u2', email: 'sara@example.com', displayName: 'سارة');
    await cloud.signIn('sara@example.com', 'secret123');
    await _settle();
    expect(store.products, isEmpty);
    expect(await db.ids('users/u2/products'), isEmpty);
    expect(store.userName, 'سارة');
  });

  group('مستند خربان في السحابة', () {
    test('ينتخطى لحاله والباقي ينزل', () async {
      await remote('products', _p('ok1', 'ثلاجة').toJson());
      await remote('products', {..._p('bad1', 'خربانة').toJson(), 'purchased': 'مو تاريخ'});
      await remote('claims', {..._c('cbad', 'ok1').toJson(), 'createdAt': 'xx'});
      await remote('claims', _c('cok', 'ok1').toJson());
      await cloud.signIn('ali@example.com', 'secret123');
      expect(store.products.map((p) => p.id), ['ok1']);
      expect(store.claims.map((c) => c.id), ['cok']);
      expect(cloud.lastError, isNull);
      expect(await db.ids('users/u1/products'), {'ok1', 'bad1'}); // ما نحذف شي ما قدرنا نقراه
    });

    test('تاريخ خيالي ما يوقف التطبيق', () async {
      await remote('products', {..._p('far', 'ثلاجة').toJson(), 'purchased': '+275760-09-13T00:00:00.000'});
      await cloud.signIn('ali@example.com', 'secret123');
      expect(store.byId('far')!.daysLeft, isA<int>());
      expect(store.expiringSoon, isEmpty);
    });
  });

  test('القواعد رفضت فاتورة وحدة: الباقي ينحفظ، وهي تبقى على الجوال «ما وصلت»', () async {
    await cloud.signIn('ali@example.com', 'secret123');
    db.refuse.add('users/u1/products/n3');
    for (var i = 0; i < 8; i++) {
      store.add(_p('n$i', 'فاتورة $i'));
    }
    await cloud.saveNow();
    expect(await db.ids('users/u1/products'), {for (var i = 0; i < 8; i++) if (i != 3) 'n$i'});
    expect(cloud.pending, isTrue);
    expect(cloud.statusOf('n2'), SaveResult.synced);
    expect(cloud.statusOf('n3'), SaveResult.pending);
    expect(store.byId('n3'), isNotNull);
    expect(db.batches, lessThan(12));
  });

  test('كل شي مرفوض: ما نغرق السيرفر بمحاولات', () async {
    await cloud.signIn('ali@example.com', 'secret123');
    for (var i = 0; i < 300; i++) {
      db.refuse.add('users/u1/products/n$i');
      store.add(_p('n$i', 'فاتورة $i'));
    }
    final before = db.batches;
    await cloud.saveNow();
    expect(db.batches - before, lessThan(100));
    expect(cloud.pending, isTrue);
  });

  test('ترتيب الحقول ونوع الرقم في السحابة يختلف: ما نرفع كل الفواتير من جديد كل ما ينفتح التطبيق', () async {
    final j = _p('r1', 'ثلاجة').toJson()..removeWhere((k, _) => k == 'invoiceImage' || k == 'warrantyImage');
    await db.doc('users/u1/products/r1').set({for (final k in j.keys.toList().reversed) k: k == 'price' ? 500 : j[k]});
    await db.doc('users/u1').set({'name': 'علي'});
    await cloud.signIn('ali@example.com', 'secret123');
    await _settle();
    expect(store.byId('r1')?.name, 'ثلاجة');
    expect(db.written, isEmpty);
    expect(cloud.pending, isFalse);
  });

  test('البيانات التجريبية ما ترجع فوق فواتير حساب مسجّل دخوله (كانت تنحذف من السحابة)', () async {
    await cloud.signIn('ali@example.com', 'secret123');
    store.add(_p('n1', 'شاشة'));
    await cloud.saveNow();
    store.resetDemo();
    store.add(_p('n2', 'مكيف'));
    await cloud.saveNow();
    expect(await db.ids('users/u1/products'), {'n1', 'n2'});
  });

  group('حذف الحساب', () {
    Future<void> withImages() async {
      await cloud.signIn('ali@example.com', 'secret123');
      store
        ..add(_p('n1', 'شاشة', invoice: image('a.jpg').path))
        ..addClaim(_c('c1', 'n1', images: [image('b.jpg').path]))
        ..addExpense(_e('e1', 25));
      await cloud.saveNow();
      for (var i = 0; i < 60 && (await db.read('users/u1/claims/c1'))?['imageRefs'] == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(storage.files.length, 2);
    }

    test('يمسح المستندات والصور والحساب', () async {
      await withImages();
      await cloud.deleteAccount('secret123');
      for (final c in ['products', 'claims', 'expenses']) {
        expect(await db.ids('users/u1/$c'), isEmpty, reason: c);
      }
      expect(await db.read('users/u1'), isNull);
      expect(storage.files, isEmpty);
      expect(user.deleted, isTrue);
      expect(cloud.signedIn, isFalse);
    });

    test('النت انقطع وقت حذف الصور: يوقف ويقول للمستخدم، وما يضيع شي', () async {
      await withImages();
      storage.deleteErrors.add(const ImageStorageException('network'));
      await expectLater(cloud.deleteAccount('secret123'), throwsA(isA<FirebaseAuthException>().having((e) => e.code, 'code', 'network-request-failed')));
      expect(user.deleted, isFalse);
      expect(cloud.signedIn, isTrue);
      expect(await db.ids('users/u1/products'), {'n1'});
      // المحاولة الثانية تكمل
      await cloud.deleteAccount('secret123');
      expect(storage.files, isEmpty);
      expect(user.deleted, isTrue);
    });

    test('النت انقطع بعد حذف الصور وكمّل المستخدم بحسابه: الصور ترتفع من جديد', () async {
      await withImages();
      db.offline = true;
      await expectLater(cloud.deleteAccount('secret123'), throwsA(isA<FirebaseAuthException>()));
      db.offline = false;
      expect(user.deleted, isFalse);
      await cloud.pull();
      for (var i = 0; i < 60 && storage.files.length < 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(storage.files.length, 2);
      expect(store.byId('n1'), isNotNull);
    });

    test('كلمة مرور غلط: ما ينحذف شي، ولها حد محاولات', () async {
      await withImages();
      user.passwordError = FirebaseAuthException(code: 'wrong-password');
      for (var i = 0; i < 5; i++) {
        await expectLater(cloud.deleteAccount('guess$i'), throwsA(isA<FirebaseAuthException>()));
      }
      await expectLater(cloud.deleteAccount('guess'), throwsA(isA<RateLimited>()));
      expect(await db.ids('users/u1/products'), {'n1'});
      expect(storage.files.length, 2);
    });

    test('تعديل وقت الحذف ما يرجع يرتفع', () async {
      await withImages();
      final deleting = cloud.deleteAccount('secret123');
      store.update(_p('n1', 'تعديل متأخر'));
      await deleting;
      await _settle();
      expect(await db.ids('users/u1/products'), isEmpty);
      expect(await db.read('users/u1'), isNull);
    });
  });

  group('تأكيد الإيميل', () {
    test('بعد ما يضغط الرابط: التوكن يتجدد من السيرفر عشان يحمل التأكيد، والصور تبدأ ترتفع', () async {
      user.verified = false;
      await cloud.signIn('ali@example.com', 'secret123');
      store.add(_p('n1', 'شاشة', invoice: image('a.jpg').path));
      await cloud.saveNow();
      await _settle();
      expect(storage.uploads, isEmpty);
      final before = user.forcedRefreshes;

      expect(await cloud.checkVerified(), isFalse); // ما ضغط للحين
      expect(user.forcedRefreshes, before);

      user.clickedLink = true;
      expect(await cloud.checkVerified(), isTrue);
      expect(user.forcedRefreshes, before + 1);
      for (var i = 0; i < 60 && storage.uploads.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(storage.uploads, ['users/u1/images/a.jpg']);
    });
  });

  test('الحساب انوقف أو انحذف من مكان ثاني: يطلع بدون ما يرفع شي', () async {
    await cloud.signIn('ali@example.com', 'secret123');
    store.add(_p('n1', 'شاشة'));
    await cloud.saveNow();
    user.tokenError = FirebaseAuthException(code: 'user-disabled');
    final before = db.batches;
    await cloud.pull();
    expect(cloud.signedIn, isFalse);
    expect(cloud.syncing, isFalse);
    expect(cloud.lastError, 'user-disabled');
    expect(db.batches, before);
  });
}
