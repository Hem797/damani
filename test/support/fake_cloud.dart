// سحابة وهمية للاختبارات: تقطع النت، وترفض مستندات مثل القواعد الحقيقية، وتوقف بنص الطلب.
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:damani/data/image_backup.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';

class TestDb extends FakeFirebaseFirestore {
  bool offline = false;

  /// مسارات ترفضها «القواعد» (الدفعة كلها ترجع، مثل السيرفر الحقيقي).
  final refuse = <String>{};

  /// كم دفعة انرسلت، ووش المستندات اللي انكتبت أو انحذفت.
  int batches = 0;
  final written = <String>[];

  /// القراءة تنتظر هذا (نت بطيء).
  Future<void>? gate;

  @override
  // ignore: type_annotate_public_apis
  Future<void> maybeThrowSecurityException(path, method) async {
    if (gate != null && method.name == 'read') await gate;
    if (offline) throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    return super.maybeThrowSecurityException(path, method);
  }

  @override
  WriteBatch batch() => _Batch(this);

  /// محتوى مستند، أو null لو ما هو موجود.
  Future<Map<String, dynamic>?> read(String path) async => (await doc(path).get()).data();

  Future<Set<String>> ids(String collection) async => {for (final d in (await this.collection(collection).get()).docs) d.id};
}

class _Batch implements WriteBatch {
  _Batch(this.db);
  final TestDb db;
  final _ops = <(String, Future<void> Function())>[];

  @override
  void set<T>(DocumentReference<T> document, T data, [SetOptions? options]) => _ops.add((document.path, () => document.set(data, options)));

  @override
  void delete(DocumentReference<Object?> document) => _ops.add((document.path, document.delete));

  @override
  void update<T>(DocumentReference<T> document, T data) => throw UnimplementedError();

  @override
  Future<void> commit() async {
    db.batches++;
    if (db.offline) throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable');
    if (_ops.any((o) => db.refuse.contains(o.$1))) throw FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied');
    for (final (path, run) in _ops) {
      await run();
      db.written.add(path);
    }
  }
}

/// مستخدم يسجّل متى تجدد التوكن، وإيميله يتأكد لما «يضغط الرابط».
// ignore: must_be_immutable
class SpyUser extends MockUser {
  SpyUser({this.verified = true, super.uid = 'u1', super.email = 'ali@example.com', super.displayName = 'علي'});
  bool verified;

  /// ضغط الرابط في إيميله (التطبيق ما يدري لين يسأل السيرفر).
  bool clickedLink = false;
  int forcedRefreshes = 0;
  bool deleted = false;

  /// خطأ يرميه تجديد التوكن (حساب موقوف مثلًا).
  Object? tokenError;

  /// خطأ يرميه التحقق من كلمة المرور.
  Object? passwordError;

  @override
  bool get emailVerified => verified;

  @override
  Future<void> reload() async {
    if (clickedLink) verified = true;
  }

  @override
  Future<String> getIdToken([bool forceRefresh = false]) async {
    if (tokenError != null) throw tokenError!;
    if (forceRefresh) forcedRefreshes++;
    return 'token';
  }

  @override
  Future<UserCredential> reauthenticateWithCredential(AuthCredential? credential) async {
    if (passwordError != null) throw passwordError!;
    return super.reauthenticateWithCredential(credential);
  }

  /// خطأ يرميه حذف الحساب نفسه (آخر خطوة).
  Object? deleteError;

  @override
  Future<void> delete() async {
    if (deleteError != null) throw deleteError!;
    deleted = true;
  }
}

/// تخزين صور وهمي في الذاكرة (بدل S3).
class FakeImageStorage implements ImageStorage {
  final files = <String, List<int>>{};
  final uploads = <String>[];
  Object? failWith;
  Duration delay = Duration.zero;

  /// أخطاء الحذف بالترتيب (null = ينحذف عادي). لما تخلص يرجع الحذف طبيعي.
  final deleteErrors = <Object?>[];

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
    await Future<void>.delayed(delay);
    if (failWith != null) throw failWith!;
    final b = files[path];
    if (b == null) throw const ImageStorageException('object-not-found');
    to.writeAsBytesSync(b);
  }

  @override
  Future<void> delete(String path) async {
    final e = deleteErrors.isEmpty ? null : deleteErrors.removeAt(0);
    if (e != null) throw e;
    files.remove(path);
  }
}
