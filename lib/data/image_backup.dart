import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// نسخة صور الفواتير وبطاقات الضمان وصور طلبات الصيانة على Amazon S3 (الميزة 2).
///
/// - التطبيق ما فيه أي مفتاح AWS (القاعدة 1): يرسل توكن دخول Firebase لسيرفر صغير (aws/lambda)،
///   والسيرفر يتحقق منه ويرجّع رابط مؤقت (5 دقايق) لملف واحد في مجلد المستخدم نفسه: users/{uid}/images/{اسم}.
/// - الفاتورة في Firestore تحفظ **اسم** الصورة بس (invoiceImageRef / warrantyImageRef / imageRefs)،
///   ومسار الصورة على الجوال ما يطلع من الجوال أبد.
/// - المنطق (متى نرفع، متى نسترجع، متى نحذف) في [Cloud] — هنا التخزين نفسه بس، عشان الاختبارات تمرر نسخة وهمية.
abstract class ImageStorage {
  Future<void> upload(String path, File file, String contentType);
  Future<void> download(String path, File to);

  /// يحذف الصورة؛ لو ما كانت موجودة ما يعتبرها خطأ.
  Future<void> delete(String path);
}

/// خطأ من تخزين الصور. [code]: unauthenticated / forbidden / object-not-found / rate-limited / not-deployed / bad-request / server-xxx / network.
class ImageStorageException implements Exception {
  const ImageStorageException(this.code);
  final String code;

  /// الخدمة نفسها مو جاهزة (مو مشكلة نت): نحاول بعدين بهدوء.
  bool get unavailable => const {'unauthenticated', 'forbidden', 'not-deployed', 'bad-request'}.contains(code);

  @override
  String toString() => 'ImageStorageException($code)';
}

class S3Config {
  S3Config._();

  /// رابط سيرفر الصور (Lambda Function URL) — يطلع من aws/deploy.sh. مو سر.
  /// فاضي = نسخة الصور مقفلة: الصور تبقى على الجوال والفواتير تتزامن عادي.
  static const endpoint = '';

  static bool get configured => endpoint.startsWith('https://');
}

/// S3 عن طريق روابط مؤقتة من سيرفر الصور.
class S3ImageStorage implements ImageStorage {
  S3ImageStorage({required this.endpoint, required this.idToken, this.requireHttps = true});

  final Uri endpoint;

  /// توكن دخول Firebase الحالي (يتجدد لحاله لو قرب ينتهي).
  final Future<String?> Function() idToken;

  /// الاختبارات تشغّل سيرفر محلي http.
  final bool requireHttps;

  static const _timeout = Duration(seconds: 20);

  String _name(String path) {
    final name = path.split('/').last;
    if (!ImageFiles.validName.hasMatch(name)) throw const ImageStorageException('bad-request');
    return name;
  }

  HttpClient _client() => HttpClient()..connectionTimeout = const Duration(seconds: 15);

  /// يطلب رابط مؤقت من السيرفر.
  Future<({String method, Uri url, Map<String, String> headers})> _presign(Map<String, Object> body) async {
    final token = await idToken();
    if (token == null) throw const ImageStorageException('unauthenticated');
    final client = _client();
    try {
      final req = await client.postUrl(endpoint).timeout(_timeout);
      req.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $token') // التوكن في الـ header مو في الرابط
        ..contentType = ContentType.json;
      req.add(utf8.encode(jsonEncode(body)));
      final res = await req.close().timeout(_timeout);
      final text = await utf8.decoder.bind(res).join().timeout(_timeout);
      switch (res.statusCode) {
        case 200:
          break;
        case 401:
          throw const ImageStorageException('unauthenticated');
        case 429:
          throw const ImageStorageException('rate-limited');
        case 400:
          throw const ImageStorageException('bad-request');
        case 403:
        case 404:
        case 503:
          throw const ImageStorageException('not-deployed');
        default:
          throw ImageStorageException('server-${res.statusCode}');
      }
      final j = jsonDecode(text) as Map<String, dynamic>;
      final url = Uri.parse(j['url'] as String);
      if (requireHttps && url.scheme != 'https') throw const ImageStorageException('bad-request');
      return (
        method: j['method'] as String,
        url: url,
        headers: {for (final e in ((j['headers'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
      );
    } on ImageStorageException {
      rethrow;
    } on SocketException {
      throw const ImageStorageException('network');
    } on TimeoutException {
      throw const ImageStorageException('network');
    } finally {
      client.close(force: true);
    }
  }

  Future<HttpClientResponse> _send(HttpClient client, ({String method, Uri url, Map<String, String> headers}) p, {Stream<List<int>>? body}) async {
    final req = await client.openUrl(p.method, p.url).timeout(_timeout);
    p.headers.forEach(req.headers.set);
    if (body != null) await req.addStream(body);
    return req.close().timeout(const Duration(seconds: 90));
  }

  @override
  Future<void> upload(String path, File file, String contentType) async {
    final size = file.lengthSync();
    final p = await _presign({'action': 'upload', 'name': _name(path), 'contentType': contentType, 'size': size});
    final client = _client();
    try {
      final res = await _send(client, p, body: file.openRead());
      await res.drain<void>();
      if (res.statusCode == 200 || res.statusCode == 412) return; // 412: موجودة من قبل (ما ننكتب فوقها)
      throw ImageStorageException(res.statusCode == 403 ? 'forbidden' : 'server-${res.statusCode}');
    } on SocketException {
      throw const ImageStorageException('network');
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> download(String path, File to) async {
    final p = await _presign({'action': 'download', 'name': _name(path)});
    final client = _client();
    final part = File('${to.path}.part');
    try {
      final res = await _send(client, p);
      if (res.statusCode == 404) {
        await res.drain<void>();
        throw const ImageStorageException('object-not-found');
      }
      if (res.statusCode != 200) {
        await res.drain<void>();
        throw ImageStorageException(res.statusCode == 403 ? 'forbidden' : 'server-${res.statusCode}');
      }
      final sink = part.openWrite();
      var n = 0;
      try {
        await for (final chunk in res.timeout(const Duration(seconds: 60))) {
          n += chunk.length;
          if (n > ImageFiles.maxBytes) throw const ImageStorageException('bad-request');
          sink.add(chunk);
        }
      } finally {
        await sink.close();
      }
      await part.rename(to.path); // الملف يظهر كامل أو ما يظهر
    } on SocketException {
      throw const ImageStorageException('network');
    } finally {
      client.close(force: true);
      if (part.existsSync()) part.deleteSync();
    }
  }

  @override
  Future<void> delete(String path) async {
    final p = await _presign({'action': 'delete', 'name': _name(path)});
    final client = _client();
    try {
      final res = await _send(client, p);
      await res.drain<void>();
      if (res.statusCode == 200 || res.statusCode == 204 || res.statusCode == 404) return;
      throw ImageStorageException(res.statusCode == 403 ? 'forbidden' : 'server-${res.statusCode}');
    } on SocketException {
      throw const ImageStorageException('network');
    } finally {
      client.close(force: true);
    }
  }
}

class ImageFiles {
  ImageFiles._();

  /// نسخة الصور في السحابة شغّالة لما يكون فيه رابط سيرفر الصور ([S3Config.endpoint]).
  static bool get cloudEnabled => S3Config.configured;

  /// أقصى حجم للصورة (نفس سيرفر الصور aws/lambda). الصور اللي يلتقطها التطبيق أصغر بكثير (عرض 1800 وجودة 82).
  static const maxBytes = 5 * 1024 * 1024;

  /// نفس نمط الاسم في aws/lambda و firestore.rules.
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
