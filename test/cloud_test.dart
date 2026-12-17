import 'package:damani/data/cloud.dart';
import 'package:damani/data/rate_limit.dart';
import 'package:damani/data/store.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Product _p(String id, String name) => Product(id: id, name: name, store: 'متجر', category: 'إلكترونيات', price: 500, purchased: today, warrantyMonths: 12, addedAt: today);

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 1400));

void main() {
  late FakeFirebaseFirestore db;
  late MockFirebaseAuth auth;
  final user = MockUser(uid: 'u1', email: 'ali@example.com', displayName: 'علي');

  Future<List<String>> remoteNames() async => [for (final d in (await db.collection('users').doc('u1').collection('products').get()).docs) d['name'] as String]..sort();

  setUp(() async {
    Limits.resetAll();
    SharedPreferences.setMockInitialValues({});
    await store.load(); // جوال جديد: بيانات تجريبية
    db = FakeFirebaseFirestore();
    auth = MockFirebaseAuth(mockUser: user);
    Cloud.instance.attach(auth, db);
  });

  tearDown(() => Cloud.instance.signOut());

  test('البيانات التجريبية ما ترتفع، والفواتير الجديدة ترتفع وتنحذف', () async {
    expect(store.isDemo, isTrue);
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    expect(store.email, 'ali@example.com');
    expect(await remoteNames(), isEmpty);

    store.add(_p('n1', 'شاشة'));
    await _settle();
    expect(await remoteNames(), ['شاشة']);

    store.update(_p('n1', 'شاشة 27'));
    await _settle();
    expect(await remoteNames(), ['شاشة 27']);

    store.remove('n1');
    await _settle();
    expect(await remoteNames(), isEmpty);
  });

  test('جوال جديد: الفواتير ترجع من الحساب بدل التجريبية', () async {
    await db.collection('users').doc('u1').set({'name': 'علي'});
    await db.collection('users').doc('u1').collection('products').doc('r1').set(_p('r1', 'ثلاجة').toJson());

    await Cloud.instance.signIn('ali@example.com', 'secret123');
    expect(store.products.map((p) => p.name), ['ثلاجة']);
    expect(store.isDemo, isFalse);
    expect(store.userName, 'علي');
  });

  test('الدمج: فواتير الجوال ترتفع وفواتير الحساب تنزل', () async {
    store.clearAll();
    store.add(_p('l1', 'مكيف'));
    await db.collection('users').doc('u1').collection('products').doc('r1').set(_p('r1', 'ثلاجة').toJson());

    await Cloud.instance.signIn('ali@example.com', 'secret123');
    expect(store.products.map((p) => p.name).toSet(), {'مكيف', 'ثلاجة'});
    expect(await remoteNames(), ['ثلاجة', 'مكيف']);
  });

  test('حذف الحساب يمسح بياناته من السحابة', () async {
    store.clearAll();
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    store.add(_p('n1', 'شاشة'));
    await _settle();
    expect(await remoteNames(), ['شاشة']);

    await Cloud.instance.deleteAccount('secret123');
    expect(await remoteNames(), isEmpty);
    expect((await db.collection('users').doc('u1').get()).exists, isFalse);
    expect(Cloud.instance.signedIn, isFalse);
  });

  test('البيانات التجريبية ما ترتفع حتى بعد أول فاتورة حقيقية وإعادة تشغيل التطبيق', () async {
    expect(store.isDemo, isTrue);
    store.add(_p('n1', 'شاشة')); // isDemo صار false والتجريبية باقية على الجوال
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    await _settle();
    expect(await remoteNames(), ['شاشة']);
  });

  test('مسارات الصور ما ترتفع للسحابة، وترجع من الجوال بعد المزامنة', () async {
    store.clearAll();
    store.add(_p('n1', 'شاشة').copyWith(invoiceImage: '/data/user/0/x/attachments/1.jpg'));
    store.addClaim(Claim(id: 'c1', productId: 'n1', issue: 'عطل', description: '', via: 'واتساب', createdAt: DateTime(2026), images: const ['/a/b.jpg']));
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    await _settle();
    final doc = (await db.collection('users').doc('u1').collection('products').doc('n1').get()).data()!;
    expect(doc.containsKey('invoiceImage'), isFalse);
    expect(doc.containsKey('warrantyImage'), isFalse);
    final claim = (await db.collection('users').doc('u1').collection('claims').doc('c1').get()).data()!;
    expect(claim.containsKey('images'), isFalse);
    // بعد سحب جديد من السحابة، الصور اللي على الجوال تبقى
    await Cloud.instance.pull();
    expect(store.byId('n1')?.invoiceImage, '/data/user/0/x/attachments/1.jpg');
    expect(store.claims.single.images, ['/a/b.jpg']);
  });

  test('مسار صورة جاي من السحابة (مثل رابط http) ما ينقبل', () async {
    store.clearAll();
    await db.collection('users').doc('u1').collection('products').doc('r1').set({..._p('r1', 'ثلاجة').toJson(), 'invoiceImage': 'http://evil.example/x.png'});
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    expect(store.byId('r1')?.invoiceImage, isNull);
  });

  test('بيانات حساب ثاني على الجوال ما تندمج في هذا الحساب', () async {
    store.clearAll();
    store.add(_p('old1', 'فاتورة حساب ثاني'));
    store.setOwner('someone-else');
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    await _settle();
    expect(store.products.map((p) => p.name), isNot(contains('فاتورة حساب ثاني')));
    expect(await remoteNames(), isEmpty);
    expect(store.ownerUid, 'u1');
  });

  group('الحسابات انتقلت لمشروع Firebase جديد', () {
    /// جوال عليه بيانات حساب من المشروع القديم، ومتزامنة معه (النسخة القديمة ما كانت تحفظ اسم المشروع).
    Future<void> oldPhone() async {
      store.clearAll();
      store
        ..login(email: 'ali@example.com', name: 'علي')
        ..setOwner('old-project-uid')
        ..add(_p('mine', 'ثلاجتي'))
        ..setTouched(const {})
        ..setSynced()
        ..setCloudProject('new-project');
    }

    test('الفواتير تبقى على الجوال، ويطلب منه يسجّل من جديد', () async {
      await oldPhone();
      expect(store.products.single.name, 'ثلاجتي');
      expect((store.loggedIn, store.ownerUid, store.synced, store.movedEmail), (false, null, false, 'ali@example.com'));
      await store.load(); // سكّر التطبيق وفتحه
      expect((store.products.single.name, store.movedEmail), ('ثلاجتي', 'ali@example.com'));
    });

    test('سجّل بنفس الإيميل: فواتيره ترتفع لحسابه الجديد وما ينحذف منها شي', () async {
      await oldPhone();
      await Cloud.instance.signIn('ali@example.com', 'secret123');
      await _settle();
      expect(store.products.single.name, 'ثلاجتي');
      expect(await remoteNames(), ['ثلاجتي']);
      expect((store.ownerUid, store.movedEmail), ('u1', null));
    });

    test('سجّل شخص ثاني على نفس الجوال: ما تروح له فواتير غيره', () async {
      await oldPhone();
      store.movedEmail = 'someone@example.com';
      await Cloud.instance.signIn('ali@example.com', 'secret123');
      await _settle();
      expect(store.products.map((p) => p.name), isNot(contains('ثلاجتي')));
      expect(await remoteNames(), isEmpty);
    });

    test('مرة وحدة بس: نفس المشروع ما يطلّعه من حسابه، ومن بدون حساب ما يتأثر', () async {
      await oldPhone();
      await Cloud.instance.signIn('ali@example.com', 'secret123');
      store.setCloudProject('new-project');
      expect((store.loggedIn, store.ownerUid), (true, 'u1'));
      await Cloud.instance.signOut(force: true);
      await store.wipeDevice();
      store
        ..loginAsGuest()
        ..setCloudProject('another');
      expect((store.loggedIn, store.movedEmail), (true, null));
    });
  });

  test('فاتورة قيمها غلط (Infinity) ما تكسر الحفظ ولا المزامنة', () async {
    store.clearAll();
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    store.add(_p('n1', 'شاشة'));
    store.add(Product(id: 'bad', name: 'خربانة', store: 'متجر', category: 'إلكترونيات', price: 10, vat: double.infinity, purchased: today, warrantyMonths: 12, addedAt: today));
    await _settle();
    expect(await remoteNames(), ['خربانة', 'شاشة']);
    final bad = (await db.collection('users').doc('u1').collection('products').doc('bad').get()).data()!;
    expect(bad['vat'], isNull);
  });
}
