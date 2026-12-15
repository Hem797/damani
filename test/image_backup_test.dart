// الميزة 2: نسخة صور الفواتير في حساب المستخدم (Amazon S3) واسترجاعها على جوال جديد.
import 'dart:io';

import 'package:damani/data/cloud.dart';
import 'package:damani/data/image_backup.dart';
import 'package:damani/data/rate_limit.dart';
import 'package:damani/data/store.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// تخزين وهمي في الذاكرة (بدل S3).
class FakeImageStorage implements ImageStorage {
  final files = <String, List<int>>{};
  final uploads = <String>[];
  Object? failWith;
  Duration delay = Duration.zero;

  @override
  Future<void> upload(String path, File file, String contentType) async {
    await Future<void>.delayed(delay);
    if (failWith != null) throw failWith!;
    expect(contentType, startsWith('image/'));
    files[path] = file.readAsBytesSync();
    uploads.add(path);
  }

  @override
  Future<void> download(String path, File to) async {
    if (failWith != null) throw failWith!;
    final b = files[path];
    if (b == null) throw const ImageStorageException('object-not-found');
    to.writeAsBytesSync(b);
  }

  @override
  Future<void> delete(String path) async => files.remove(path);
}

Product _p(String id, {String? invoice, String? warranty}) =>
    Product(id: id, name: 'شاشة', store: 'جرير', category: 'إلكترونيات', price: 900, purchased: today, warrantyMonths: 12, addedAt: today, invoiceImage: invoice, warrantyImage: warranty);

Future<void> until(bool Function() ok, {String reason = '', int tries = 300}) async {
  for (var i = 0; i < tries && !ok(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  expect(ok(), isTrue, reason: reason);
}

void main() {
  late Directory tmp, attachments;
  late FakeFirebaseFirestore db;
  late FakeImageStorage storage;
  late MockFirebaseAuth auth;

  File image(String name, {int bytes = 2000}) => File('${tmp.path}/$name')..writeAsBytesSync(List.filled(bytes, 7));
  Future<Map<String, dynamic>?> remote(String col, String id) async => (await db.doc('users/u1/$col/$id').get()).data();

  setUp(() async {
    Limits.resetAll();
    SharedPreferences.setMockInitialValues({});
    await store.load();
    store.clearAll();
    tmp = Directory.systemTemp.createTempSync('damani-img-');
    attachments = Directory('${tmp.path}/attachments')..createSync();
    ImageFiles.attachmentsDir = () async => attachments;
    db = FakeFirebaseFirestore();
    storage = FakeImageStorage();
    auth = MockFirebaseAuth(mockUser: MockUser(uid: 'u1', email: 'ali@example.com'));
    Cloud.instance.attach(auth, db, images: storage);
  });

  tearDown(() async {
    await Cloud.instance.signOut();
    tmp.deleteSync(recursive: true);
  });

  test('صورة الفاتورة ترتفع لحساب صاحبها، واسمها بس ينحفظ مع الفاتورة', () async {
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    final f = image('1733990000123.jpg');
    store.add(_p('n1', invoice: f.path));
    expect(await Cloud.instance.saveNow(), SaveResult.synced); // البيانات ما تنتظر الصور
    await until(() => storage.files.containsKey('users/u1/images/1733990000123.jpg'), reason: 'الصورة ما ارتفعت');
    await until(() => Cloud.instance.imagesPending == 0);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final doc = await remote('products', 'n1');
    expect(doc?['invoiceImageRef'], '1733990000123.jpg');
    expect(doc?.containsKey('invoiceImage'), isFalse); // مسار الجوال ما يطلع
    expect(doc.toString(), isNot(contains(tmp.path)));
  });

  test('إيميل ما تأكد: الصور ما ترتفع (تبقى على الجوال)، والفواتير تتزامن عادي', () async {
    auth = MockFirebaseAuth(mockUser: MockUser(uid: 'u1', email: 'ali@example.com', isEmailVerified: false));
    Cloud.instance.attach(auth, db, images: storage);
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    expect(Cloud.instance.emailVerified, isFalse);
    store.add(_p('n1', invoice: image('1733990000123.jpg').path));
    expect(await Cloud.instance.saveNow(), SaveResult.synced);
    await Cloud.instance.syncImages();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(storage.uploads, isEmpty);
    expect(await remote('products', 'n1'), isNotNull);
    expect(await Cloud.instance.checkVerified(), isFalse);
  });

  test('إعادة إرسال رابط التأكيد لها حد', () async {
    auth = MockFirebaseAuth(mockUser: MockUser(uid: 'u1', email: 'ali@example.com', isEmailVerified: false));
    Cloud.instance.attach(auth, db, images: storage);
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    for (var i = 0; i < 3; i++) {
      await Cloud.instance.resendVerification();
    }
    expect(Cloud.instance.resendVerification, throwsA(isA<RateLimited>()));
  });

  test('ما ترتفع نفس الصورة مرتين', () async {
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    store.add(_p('n1', invoice: image('1733990000123.jpg').path));
    await Cloud.instance.saveNow();
    await until(() => storage.uploads.length == 1);
    store.update(_p('n1', invoice: image('1733990000123.jpg').path).copyWith(name: 'شاشة 27'));
    await Cloud.instance.saveNow();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(storage.uploads.length, 1);
  });

  test('جوال جديد: الصور ترجع مع الفواتير', () async {
    storage.files['users/u1/images/1733990000123.jpg'] = [1, 2, 3];
    storage.files['users/u1/images/1733990000456.png'] = [4, 5];
    storage.files['users/u1/images/1733990000789.jpg'] = [6];
    await db.doc('users/u1/products/r1').set({..._p('r1').toJson(), 'invoiceImageRef': '1733990000123.jpg', 'warrantyImageRef': '1733990000456.png'}..remove('invoiceImage'));
    await db.doc('users/u1/claims/c1').set({
      ...Claim(id: 'c1', productId: 'r1', issue: 'عطل', description: '', via: 'واتساب', createdAt: today).toJson(),
      'imageRefs': ['1733990000789.jpg'],
    }..remove('images'));

    await Cloud.instance.signIn('ali@example.com', 'secret123');
    await until(() => store.byId('r1')?.invoiceImage != null && store.byId('r1')?.warrantyImage != null, reason: 'صور الفاتورة ما نزلت');
    await until(() => store.claimById('c1')?.images.isNotEmpty ?? false, reason: 'صور الطلب ما نزلت');
    expect(File(store.byId('r1')!.invoiceImage!).readAsBytesSync(), [1, 2, 3]);
    expect(File(store.byId('r1')!.warrantyImage!).readAsBytesSync(), [4, 5]);
    expect(File(store.claimById('c1')!.images.single).readAsBytesSync(), [6]);
    expect(store.byId('r1')!.invoiceImage, startsWith(attachments.path));
    expect(Cloud.instance.imagesRestoring, 0);
    // الاسترجاع ما يمسح الأسماء من السحابة ولا يعيد رفع الصور
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect((await remote('products', 'r1'))?['invoiceImageRef'], '1733990000123.jpg');
    expect(storage.uploads, isEmpty);
  });

  test('قبل ما تنزل الصور، المزامنة ما تمسح أسماءها من السحابة', () async {
    storage.failWith = const ImageStorageException('network'); // النت مقطوع للصور
    await db.doc('users/u1/products/r1').set({..._p('r1').toJson(), 'invoiceImageRef': '1733990000123.jpg'}..remove('invoiceImage'));
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    store.update(store.byId('r1')!.copyWith(name: 'اسم جديد'));
    await Cloud.instance.saveNow();
    final doc = await remote('products', 'r1');
    expect(doc?['name'], 'اسم جديد');
    expect(doc?['invoiceImageRef'], '1733990000123.jpg');
  });

  test('حذف الفاتورة يحذف صورتها من السحابة', () async {
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    store.add(_p('n1', invoice: image('1733990000123.jpg').path));
    await Cloud.instance.saveNow();
    await until(() => storage.files.isNotEmpty);
    store.remove('n1');
    await Cloud.instance.saveNow();
    await until(() => storage.files.isEmpty, reason: 'الصورة بقت في السحابة');
  });

  test('ملفات كبيرة (فوق 5 ميقا) أو مو صور ما ترتفع', () async {
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    store.add(_p('n1', invoice: image('1733990000123.jpg', bytes: ImageFiles.maxBytes + 1).path, warranty: image('notes.txt').path));
    await Cloud.instance.saveNow();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(storage.uploads, isEmpty);
    expect(Cloud.instance.imagesPending, 0);
  });

  test('خدمة الصور مو مفعّلة: البيانات تتزامن عادي والصور تبقى على الجوال', () async {
    storage.failWith = const ImageStorageException('not-deployed');
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    store.add(_p('n1', invoice: image('1733990000123.jpg').path));
    expect(await Cloud.instance.saveNow(), SaveResult.synced);
    await until(() => Cloud.instance.imagesUnavailable);
    expect(Cloud.instance.lastError, isNull);
    expect(File(store.byId('n1')!.invoiceImage!).existsSync(), isTrue);
  });

  test('الحفظ ما ينتظر رفع الصور (ما يتأخر «تم»)', () async {
    storage.delay = const Duration(seconds: 5);
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    store.add(_p('n1', invoice: image('1733990000123.jpg').path));
    final sw = Stopwatch()..start();
    expect(await Cloud.instance.saveNow(), SaveResult.synced);
    expect(sw.elapsed, lessThan(const Duration(seconds: 2)));
    await until(() => storage.uploads.isNotEmpty, tries: 400); // الرفع يكمل بالخلفية
  });

  test('أسماء صور غريبة من السحابة تنتجاهل (ما تصير مسار)', () async {
    await db.doc('users/u1/products/r1').set({..._p('r1').toJson(), 'invoiceImageRef': '../../etc/passwd', 'warrantyImageRef': 'https://evil.example/x.jpg'}..remove('invoiceImage'));
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(store.byId('r1')?.invoiceImage, isNull);
    expect(store.byId('r1')?.warrantyImage, isNull);
    expect(Cloud.instance.imagesRestoring, 0);
  });

  test('صور البيانات التجريبية ما ترتفع', () async {
    await store.load();
    SharedPreferences.setMockInitialValues({});
    await store.load(); // جوال جديد: تجريبية
    expect(store.isDemo, isTrue);
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    await Cloud.instance.syncImages();
    expect(storage.uploads, isEmpty);
  });

  test('حذف الحساب يحذف صوره من السحابة', () async {
    await Cloud.instance.signIn('ali@example.com', 'secret123');
    store.add(_p('n1', invoice: image('1733990000123.jpg').path));
    await Cloud.instance.saveNow();
    await until(() => storage.files.isNotEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await Cloud.instance.deleteAccount('secret123');
    expect(storage.files, isEmpty);
  });

  test('أسماء الملفات ونوعها', () {
    expect(ImageFiles.nameOf('/var/x/attachments/1733990000123.jpg'), '1733990000123.jpg');
    expect(ImageFiles.nameOf(r'C:\x\1.PNG'), '1.PNG');
    expect(ImageFiles.nameOf('/x/a b.jpg'), isNull);
    expect(ImageFiles.nameOf('/x/script.js'), isNull);
    expect(ImageFiles.nameOf(null), isNull);
    expect(ImageFiles.contentType('a.HEIC'), 'image/heic');
  });
}
