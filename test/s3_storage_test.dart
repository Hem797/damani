// عميل S3 في التطبيق (lib/data/image_backup.dart) على سيرفر محلي وهمي يمثّل سيرفر الصور و S3.
import 'dart:convert';
import 'dart:io';

import 'package:damani/data/image_backup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late HttpServer server;
  late Directory tmp;
  final objects = <String, List<int>>{};
  final presignBodies = <Map<String, dynamic>>[];
  final auths = <String?>[];
  var presignStatus = 200;
  var s3Status = <String, int>{};

  setUp(() async {
    objects.clear();
    presignBodies.clear();
    auths.clear();
    presignStatus = 200;
    s3Status = {};
    tmp = Directory.systemTemp.createTempSync('damani-s3-');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final base = 'http://127.0.0.1:${server.port}';
      if (req.uri.path == '/presign') {
        auths.add(req.headers.value(HttpHeaders.authorizationHeader));
        final body = jsonDecode(await utf8.decoder.bind(req).join()) as Map<String, dynamic>;
        presignBodies.add(body);
        req.response.statusCode = presignStatus;
        if (presignStatus == 200) {
          final name = body['name'];
          final method = {'upload': 'PUT', 'download': 'GET', 'delete': 'DELETE'}[body['action']]!;
          final headers = body['action'] == 'upload' ? {'content-type': body['contentType'], 'content-length': '${body['size']}', 'if-none-match': '*'} : {};
          req.response.write(jsonEncode({'method': method, 'url': '$base/s3/users/u1/images/$name?X-Amz-Signature=x', 'headers': headers, 'expiresIn': 300}));
        }
        await req.response.close();
        return;
      }
      final key = req.uri.path.replaceFirst('/s3/', '');
      final forced = s3Status[req.method];
      if (forced != null) {
        await req.drain<void>();
        req.response.statusCode = forced;
      } else if (req.method == 'PUT') {
        expect(req.headers.value('if-none-match'), '*');
        expect(req.headers.contentType?.mimeType, 'image/jpeg');
        final bytes = await req.fold<List<int>>([], (a, b) => a..addAll(b));
        expect(bytes.length, req.headers.contentLength);
        if (objects.containsKey(key)) {
          req.response.statusCode = 412;
        } else {
          objects[key] = bytes;
        }
      } else if (req.method == 'GET') {
        final b = objects[key];
        if (b == null) {
          req.response.statusCode = 404;
        } else {
          req.response.add(b);
        }
      } else if (req.method == 'DELETE') {
        objects.remove(key);
        req.response.statusCode = 204;
      }
      await req.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    tmp.deleteSync(recursive: true);
  });

  S3ImageStorage storage({String? token = 'id-token-1', bool https = false}) =>
      S3ImageStorage(endpoint: Uri.parse('http://127.0.0.1:${server.port}/presign'), idToken: () async => token, requireHttps: https);

  File file(String name, List<int> bytes) => File('${tmp.path}/$name')..writeAsBytesSync(bytes);

  test('رفع ثم تنزيل ثم حذف', () async {
    final s = storage();
    await s.upload('users/u1/images/1733990000123.jpg', file('1733990000123.jpg', [1, 2, 3, 4]), 'image/jpeg');
    expect(objects['users/u1/images/1733990000123.jpg'], [1, 2, 3, 4]);
    expect(presignBodies.first, {'action': 'upload', 'name': '1733990000123.jpg', 'contentType': 'image/jpeg', 'size': 4});
    expect(auths.first, 'Bearer id-token-1'); // التوكن في الـ header

    final out = File('${tmp.path}/restored.jpg');
    await s.download('users/u1/images/1733990000123.jpg', out);
    expect(out.readAsBytesSync(), [1, 2, 3, 4]);

    await s.delete('users/u1/images/1733990000123.jpg');
    expect(objects, isEmpty);
    await s.delete('users/u1/images/1733990000123.jpg'); // حذفها مرة ثانية مو خطأ
  });

  test('اسم المستخدم ما يطلع من التطبيق: نرسل اسم الملف بس، والسيرفر يحدد المجلد', () async {
    await storage().upload('users/someone-else/images/a1.jpg', file('a1.jpg', [9]), 'image/jpeg');
    expect(presignBodies.single.keys, unorderedEquals(['action', 'name', 'contentType', 'size']));
    expect(jsonEncode(presignBodies.single), isNot(contains('someone-else')));
  });

  test('صورة موجودة من قبل (412) تعتبر مرفوعة', () async {
    objects['users/u1/images/a1.jpg'] = [7];
    await storage().upload('users/u1/images/a1.jpg', file('a1.jpg', [1]), 'image/jpeg');
    expect(objects['users/u1/images/a1.jpg'], [7]); // ما انكتبت فوقها
  });

  test('صورة مو موجودة: object-not-found، وما يبقى ملف ناقص', () async {
    final out = File('${tmp.path}/x.jpg');
    await expectLater(storage().download('users/u1/images/nope.jpg', out), throwsA(isA<ImageStorageException>().having((e) => e.code, 'code', 'object-not-found')));
    expect(out.existsSync(), isFalse);
    expect(File('${out.path}.part').existsSync(), isFalse);
  });

  test('أخطاء السيرفر تتحول لأكواد واضحة', () async {
    for (final (status, code, unavailable) in const [(401, 'unauthenticated', true), (429, 'rate-limited', false), (503, 'not-deployed', true), (500, 'server-500', false)]) {
      presignStatus = status;
      await expectLater(
        storage().upload('users/u1/images/a1.jpg', file('a1.jpg', [1]), 'image/jpeg'),
        throwsA(isA<ImageStorageException>().having((e) => e.code, 'code', code).having((e) => e.unavailable, 'unavailable', unavailable)),
      );
    }
  });

  test('رابط S3 مرفوض (403) = forbidden', () async {
    s3Status['PUT'] = 403;
    await expectLater(storage().upload('users/u1/images/a1.jpg', file('a1.jpg', [1]), 'image/jpeg'), throwsA(isA<ImageStorageException>().having((e) => e.code, 'code', 'forbidden')));
  });

  test('بدون دخول ما نطلب شي', () async {
    await expectLater(storage(token: null).upload('users/u1/images/a1.jpg', file('a1.jpg', [1]), 'image/jpeg'), throwsA(isA<ImageStorageException>().having((e) => e.code, 'code', 'unauthenticated')));
    expect(presignBodies, isEmpty);
  });

  test('في التطبيق الحقيقي: رابط مو https ينرفض', () async {
    await expectLater(storage(https: true).download('users/u1/images/a1.jpg', File('${tmp.path}/a.jpg')), throwsA(isA<ImageStorageException>().having((e) => e.code, 'code', 'bad-request')));
  });

  test('اسم ملف غريب ما يوصل للسيرفر، والمسار ما يرسل إلا اسم الملف الأخير', () async {
    await expectLater(storage().delete('users/u1/images/a b.jpg'), throwsA(isA<ImageStorageException>()));
    await expectLater(storage().delete('users/u1/images/x.exe.js'), throwsA(isA<ImageStorageException>()));
    expect(presignBodies, isEmpty);
    await storage().delete('users/u1/images/../../x.jpg');
    expect(presignBodies.single['name'], 'x.jpg');
  });

  test('ملف أكبر من 5 ميقا في التنزيل ينقطع وما ينحفظ', () async {
    objects['users/u1/images/big.jpg'] = List.filled(ImageFiles.maxBytes + 10, 1);
    final out = File('${tmp.path}/big.jpg');
    await expectLater(storage().download('users/u1/images/big.jpg', out), throwsA(isA<ImageStorageException>()));
    expect(out.existsSync(), isFalse);
  });

  test('بدون رابط سيرفر: نسخة الصور مقفلة', () {
    expect(S3Config.configured, S3Config.endpoint.startsWith('https://'));
    expect(ImageFiles.cloudEnabled, S3Config.configured);
  });
}
