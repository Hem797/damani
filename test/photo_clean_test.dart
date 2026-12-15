// موقع التصوير وبيانات الجوال ما تطلع مع صور الفواتير، والملفات المؤقتة ما تبقى على الجوال.
// الصور هنا مولّدة: فيها موقع (GPS) ونوع جوال وتعليق وبيانات بعد نهاية الملف، واتجاهها مقلوب.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:damani/data/device.dart';
import 'package:damani/data/image_backup.dart';
import 'package:damani/data/photo_clean.dart';
import 'package:flutter_test/flutter_test.dart';

final baseline = base64Decode(
    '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'
);

/// 10 طبقات (progressive): بعد كل مسح فيه أجزاء ثانية.
final progressive = base64Decode(
    '/9j/4AAQSkZJRgABAQAAAQABAAD/4QDoRXhpZgAATU0AKgAAAAgABQEPAAIAAAAMAAAASgEQAAIAAAAPAAAAVgESAAMAAAABAAMAAAEyAAIAAAAUAAAAZoglAAQAAAABAAAAegAAAABTZWNyZXRNYWtlcgBTZWNy'
    'ZXRQaG9uZSA5OQAAMjAyNjoxMjoxNSAxMDowMDowMAAABAABAAIAAAACTgAAAAACAAUAAAADAAAAsAADAAIAAAACRQAAAAAEAAUAAAADAAAAyAAAAAAAAAAaAAAAAQAAAAUAAAABAAL8IQAAE4gAAAArAAAAAQAA'
    'ADsAAAABAAXdQQAAJxD//gAQc2VjcmV0IGNvbW1lbnT/2wBDAAYEBQYFBAYGBQYHBwYIChAKCgkJChQODwwQFxQYGBcUFhYaHSUfGhsjHBYWICwgIyYnKSopGR8tMC0oMCUoKSj/2wBDAQcHBwoIChMKChMoGhYa'
    'KCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCgoKCj/wgARCAAQACADASIAAhEBAxEB/8QAFgABAQEAAAAAAAAAAAAAAAAAAAUG/8QAFgEBAQEAAAAAAAAAAAAAAAAABQYH/9oA'
    'DAMBAAIQAxAAAAGEDrKS1pzN/wD/xAAUEAEAAAAAAAAAAAAAAAAAAAAw/9oACAEBAAEFAg//xAAWEQEBAQAAAAAAAAAAAAAAAAAAFGH/2gAIAQMBAT8BWY//xAAYEQACAwAAAAAAAAAAAAAAAAAAFmOh4f/aAAgB'
    'AgEBPwEY47w//8QAFBABAAAAAAAAAAAAAAAAAAAAMP/aAAgBAQAGPwIP/8QAFBABAAAAAAAAAAAAAAAAAAAAMP/aAAgBAQABPyEP/9oADAMBAAIAAwAAABD3H//EABcRAQADAAAAAAAAAAAAAAAAAAAR4fD/2gAI'
    'AQMBAT8Qbmn/xAAUEQEAAAAAAAAAAAAAAAAAAAAQ/9oACAECAQE/EDv/xAAUEAEAAAAAAAAAAAAAAAAAAAAw/9oACAEBAAE/EA//2VRSQUlMSU5HLVNFQ1JFVA=='
);

final png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAACAAAAAQCAIAAAD4YuoOAAAAFnRFWHRDb21tZW50AHNlY3JldCBjb21tZW50OWUaeQAAACBpVFh0WE1MOmNvbS5hZG9iZS54bXAAAAAAAHNlY3JldCB4bXC8OB40AAAACXBIWXMA'
    'AAsTAAALEwEAmpwYAAAA4GVYSWZNTQAqAAAACAAFAQ8AAgAAAAwAAABKARAAAgAAAA8AAABWARIAAwAAAAEAAQAAATIAAgAAABQAAABmiCUABAAAAAEAAAB6AAAAAFNlY3JldE1ha2VyAFNlY3JldFBob25lIDk5'
    'AAAyMDI2OjEyOjE1IDEwOjAwOjAwAAAEAAEAAgAAAAJOAAAAAAIABQAAAAMAAACwAAMAAgAAAAJFAAAAAAQABQAAAAMAAADIAAAAAAAAABoAAAABAAAABQAAAAEAAvwhAAATiAAAACsAAAABAAAAOwAAAAEABd1B'
    'AAAnEEauFsoAAAAySURBVHicY7ygoMBACghg2ECSeiYGGgOmUQsIgVELCAIWBlLBlIARFkRMoxYQAkPfAgBBeQMWxPlHxQAAAABJRU5ErkJgglRSQUlMSU5HLVNFQ1JFVA=='
);

bool has(Uint8List b, String s) => latin1.decode(b).contains(s);
const secrets = ['SecretMaker', 'SecretPhone', '2026:12:15', 'secret', 'TRAILING'];

/// الصورة مثل ما يرسمها التطبيق: العرض والارتفاع (بعد الاتجاه) وكل البكسلات.
Future<(int, int, List<int>)> pixels(Uint8List b) async {
  final frame = await (await ui.instantiateImageCodec(b)).getNextFrame();
  final data = await frame.image.toByteData();
  return (frame.image.width, frame.image.height, data!.buffer.asUint8List());
}

void main() {
  for (final (name, photo, width) in [('JPEG عادي مقلوب 90°', baseline, 16), ('JPEG تدريجي مقلوب 180°', progressive, 32), ('PNG', png, 32)]) {
    test('$name: البيانات المخفية تنشال، والصورة نفسها تبقى مثل ما هي', () async {
      expect(has(photo, 'SecretPhone'), isTrue);
      final clean = PhotoClean.clean(photo);
      expect(clean.length, lessThan(photo.length));
      for (final s in secrets) {
        expect(has(clean, s), isFalse, reason: s);
      }
      final before = await pixels(photo), after = await pixels(clean);
      expect((after.$1, after.$2), (before.$1, before.$2));
      expect(after.$1, width);
      expect(after.$3, before.$3);
      // ينظّف مرة وحدة: الثانية ما تغيّر شي
      expect(PhotoClean.clean(clean), clean);
    });
  }

  test('من EXIF يبقى الاتجاه بس، وملف الألوان يبقى', () {
    final clean = PhotoClean.clean(baseline);
    expect('Exif'.allMatches(latin1.decode(clean)).length, 1);
    final at = latin1.decode(clean).indexOf('Exif');
    expect((clean[at - 2] << 8) | clean[at - 1], 34); // 34 بايت: ما يكفي لموقع
    expect(has(clean, 'ICC_PROFILE'), isTrue);
  });

  test('ملف مقطوع أو مو صورة: يرجع مثل ما هو، وولا تخريب عشوائي يوقف التطبيق', () {
    expect(PhotoClean.clean(Uint8List(0)), isEmpty);
    expect(PhotoClean.clean(utf8.encode('مو صورة')), utf8.encode('مو صورة'));
    expect(PhotoClean.clean(Uint8List.fromList(List.filled(500, 7))), List.filled(500, 7));
    final r = Random(7);
    final watch = Stopwatch()..start();
    for (final photo in [baseline, progressive, png]) {
      for (var i = 1; i < photo.length; i += 7) {
        PhotoClean.clean(Uint8List.sublistView(photo, 0, i));
      }
      for (var n = 0; n < 4000; n++) {
        final b = Uint8List.fromList(photo);
        for (var k = 0; k <= r.nextInt(6); k++) {
          b[r.nextInt(b.length)] = r.nextInt(256);
        }
        PhotoClean.clean(b);
      }
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
  });

  group('الملفات', () {
    late Directory tmp, attachments;
    final original = Device.tempRoots;

    setUp(() {
      tmp = Directory.systemTemp.createTempSync('damani-photo-');
      attachments = Directory('${tmp.path}/docs/attachments')..createSync(recursive: true);
      ImageFiles.attachmentsDir = () async => attachments;
    });
    tearDown(() {
      Device.tempRoots = original;
      tmp.deleteSync(recursive: true);
    });

    File file(String path, {Duration age = Duration.zero}) => File('${tmp.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync('x')
      ..setLastModifiedSync(DateTime.now().subtract(age));

    test('صورة المستخدم تنحفظ نظيفة، ونوعها من محتواها', () async {
      final path = await Device.savePhoto(baseline);
      expect(path, matches(RegExp(r'/attachments/\d+\.jpg$')));
      expect(has(File(path).readAsBytesSync(), 'SecretPhone'), isFalse);
      expect(ImageFiles.nameOf(path), isNotNull); // ينقبل للرفع
      expect(await Device.savePhoto(png), endsWith('.png'));
    });

    test('صورة قديمة على الجوال تتنظّف في مكانها', () async {
      final f = File('${attachments.path}/old.jpg')..writeAsBytesSync(baseline);
      expect(await PhotoClean.cleanFile(f), isTrue);
      expect(has(f.readAsBytesSync(), 'SecretPhone'), isFalse);
      expect(await PhotoClean.cleanFile(f), isFalse);
      expect(attachments.listSync().length, 1); // ما بقى ملف ثاني
    });

    test('حذف المرفقات: داخل مجلد صور التطبيق بس', () {
      final mine = File('${attachments.path}/1.jpg')..writeAsStringSync('x');
      final other = file('docs/secret.jpg'), up = file('docs/x.jpg');
      Device.deleteAttachments([mine.path, other.path, '${attachments.path}/../x.jpg', '${attachments.path}/missing.jpg']);
      expect(mine.existsSync(), isFalse);
      expect(other.existsSync(), isTrue);
      expect(up.existsSync(), isTrue);
    });

    test('الملفات المؤقتة: نسخ المستخدم تنمسح، وملفات غيرنا تبقى', () async {
      final cache = Directory('${tmp.path}/cache')..createSync();
      Device.tempRoots = () async => [cache, Directory('${tmp.path}/not-there')];
      final private = [
        file('cache/damani-backup-2026-12-15.json'),
        file('cache/damani-sale-1.png'),
        file('cache/image_picker_ABC.jpg'),
        file('cache/7f3a/IMG_0001.HEIC'),
        file('cache/file_picker/9/invoice backup'),
        file('cache/flutter_file_picker/9/backup.json'),
        file('cache/share_plus/damani-backup-old.json', age: const Duration(hours: 3)),
      ];
      final sharing = file('cache/share_plus/damani-backup-new.json');
      final others = [file('cache/flutter_engine/shader.bin'), file('cache/com.google.firebase/settings.json'), file('cache/notes.txt')];
      await Device.cleanTemp();
      expect([for (final f in private) if (f.existsSync()) f.path], isEmpty);
      expect(sharing.existsSync(), isTrue, reason: 'انشارك قبل شوي: التطبيق الثاني ممكن لسا يقراه');
      expect(others.every((f) => f.existsSync()), isTrue);
      await Device.cleanTemp(all: true); // الخروج
      expect(sharing.existsSync(), isFalse);
      expect(others.every((f) => f.existsSync()), isTrue);
    });

    test('على الكمبيوتر ما نلمس المجلد المؤقت المشترك', () async {
      expect(await original(), isEmpty);
    });

    test('الخروج يمسح الصور كلها', () async {
      File('${attachments.path}/1.jpg').writeAsStringSync('x');
      await Device.wipeLocalFiles();
      expect(attachments.existsSync(), isFalse);
    });
  });
}
