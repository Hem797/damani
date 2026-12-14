import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:path_provider/path_provider.dart';

/// نسخة صور الفواتير وبطاقات الضمان وصور طلبات الصيانة في Firebase Storage (الميزة 2).
///
/// - مكان الصور: `users/{uid}/images/{اسم الملف}` — storage.rules تمنع أي أحد غير صاحب الحساب.
/// - الفاتورة في Firestore تحفظ **اسم** الصورة بس (invoiceImageRef / warrantyImageRef / imageRefs)،
///   ومسار الصورة على الجوال ما يطلع من الجوال أبد.
/// - المنطق (متى نرفع، متى نسترجع، متى نحذف) في [Cloud] — هنا التخزين نفسه بس، عشان الاختبارات تمرر نسخة وهمية.
abstract class ImageStorage {
  Future<void> upload(String path, File file, String contentType);
  Future<void> download(String path, File to);

  /// يحذف الصورة؛ لو ما كانت موجودة ما يعتبرها خطأ.
  Future<void> delete(String path);
}

class FirebaseImageStorage implements ImageStorage {
  FirebaseImageStorage(this._storage);
  final FirebaseStorage _storage;

  @override
  Future<void> upload(String path, File file, String contentType) async {
    await _storage.ref(path).putFile(file, SettableMetadata(contentType: contentType));
  }

  @override
  Future<void> download(String path, File to) async {
    await _storage.ref(path).writeToFile(to);
  }

  @override
  Future<void> delete(String path) async {
    try {
      await _storage.ref(path).delete();
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') rethrow;
    }
  }
}

class ImageFiles {
  ImageFiles._();

  /// نسخة الصور في السحابة مقفلة لين ينفعّل Firebase Storage (يحتاج خطة Blaze في damani-qu).
  /// بعد التفعيل ورفع storage.rules: خلّها true. وهي مقفلة، الصور تبقى على الجوال والفواتير تتزامن عادي.
  static const cloudEnabled = false;

  /// أقصى حجم للصورة (نفس storage.rules). الصور اللي يلتقطها التطبيق أصغر بكثير (عرض 1800 وجودة 82).
  static const maxBytes = 5 * 1024 * 1024;

  /// نفس نمط الاسم في storage.rules و firestore.rules.
  static final validName = RegExp(r'^[A-Za-z0-9_-]{1,80}[.][A-Za-z]{3,4}$');

  static const _types = {'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png', 'heic': 'image/heic', 'heif': 'image/heif', 'webp': 'image/webp'};

  /// اسم الملف من مساره على الجوال (لو اسمه بالنمط المسموح ونوعه صورة).
  static String? nameOf(String? path) {
    if (path == null || path.isEmpty) return null;
    final name = path.split(RegExp(r'[/\\]')).last;
    return validName.hasMatch(name) && contentType(name) != null ? name : null;
  }

  static String? contentType(String name) => _types[name.split('.').last.toLowerCase()];

  /// مجلد صور التطبيق على الجوال (نفس [Device.pickImage]). الاختبارات تبدله بمجلد مؤقت.
  static Future<Directory> Function() attachmentsDir = () async {
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/attachments');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  };
}
