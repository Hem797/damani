import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'store.dart';

/// النسخة الاحتياطية: ملف واحد فيه كل الفواتير وطلبات الضمان والصور.
/// تحفظه في الملفات أو iCloud / Google Drive أو ترسله لنفسك، وترجعه متى ما بغيت.
class Backup {
  Backup._();

  static const _app = 'damani';
  static const _version = 1;

  /// أكبر حجم لملف النسخة (حماية من ملف ضخم يعلّق التطبيق).
  static const maxBytes = 150 * 1024 * 1024;

  /// يجهّز محتوى النسخة (مع الصور مضمّنة).
  static Future<Map<String, dynamic>> build() async {
    final data = store.backupData();
    final files = <String, String>{};
    if (!kIsWeb) {
      for (final path in store.attachmentPaths()) {
        final f = File(path);
        if (f.existsSync()) files[_name(path)] = base64Encode(await f.readAsBytes());
      }
    }
    return {'app': _app, 'version': _version, 'exportedAt': DateTime.now().toIso8601String(), ...data, 'files': files};
  }

  /// يصدّر النسخة ويفتح قائمة المشاركة (حفظ في الملفات، Drive، واتساب...).
  static Future<bool> export() async {
    try {
      final json = jsonEncode(await build());
      final stamp = DateTime.now().toIso8601String().substring(0, 10);
      final name = 'damani-backup-$stamp.json';
      if (kIsWeb) {
        await SharePlus.instance.share(ShareParams(files: [XFile.fromData(utf8.encode(json), mimeType: 'application/json', name: name)], fileNameOverrides: [name]));
        return true;
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$name');
      await file.writeAsString(json);
      final r = await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'application/json')], subject: 'نسخة احتياطية من ضماني'));
      return r.status != ShareResultStatus.unavailable;
    } catch (e) {
      debugPrint('Backup.export failed: ${e.runtimeType}');
      return false;
    }
  }

  /// يختار ملف نسخة ويرجّع البيانات. يرجّع عدد الفواتير، أو null إذا ألغى، أو يرمي خطأ مفهوم.
  static Future<int?> import() async {
    final picked = await FilePicker.pickFiles(type: FileType.any);
    if (picked.isEmpty) return null;
    final f = picked.first;
    if ((f.lengthSync() ?? await f.length() ?? 0) > maxBytes) throw const BackupError('الملف كبير جدًا');
    final List<int> bytes;
    try {
      bytes = await f.readAsBytes();
    } catch (_) {
      throw const BackupError('ما قدرنا نقرأ الملف');
    }
    return restore(utf8.decode(bytes));
  }

  /// يرجّع نسخة من نصها (JSON).
  static Future<int> restore(String text) async {
    Map<String, dynamic> j;
    try {
      j = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      throw const BackupError('الملف مو نسخة احتياطية من ضماني');
    }
    if (j['app'] != _app || j['products'] is! List) throw const BackupError('الملف مو نسخة احتياطية من ضماني');
    if ((j['version'] as num? ?? 0) > _version) throw const BackupError('النسخة من إصدار أحدث، حدّث التطبيق أول');

    // نكتب الصور في مجلد التطبيق ونعدّل مساراتها
    final renamed = <String, String>{};
    final files = (j['files'] as Map?)?.cast<String, String>() ?? const {};
    if (!kIsWeb && files.isNotEmpty) {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/attachments');
      if (!folder.existsSync()) folder.createSync(recursive: true);
      for (final e in files.entries) {
        final safe = _safeName(e.key);
        final dest = '${folder.path}/$safe';
        await File(dest).writeAsBytes(base64Decode(e.value));
        renamed[safe] = dest;
      }
    }
    // الصورة لازم تكون داخل ملف النسخة نفسه: أي مسار ثاني يُتجاهل، عشان ملف معدّل ما يقدر
    // يربط فاتورة بملف خاص داخل التطبيق (وبعدها يطلع مع النسخة الاحتياطية الجاية).
    String? fix(Object? path) {
      if (path is! String || path.isEmpty) return null;
      if (kIsWeb) return path;
      return renamed[_safeName(_name(path))];
    }

    try {
      return store.restoreBackup(j, fix);
    } catch (_) {
      throw const BackupError('الملف تالف أو ناقص');
    }
  }

  static String _name(String path) => path.split(RegExp(r'[/\\]')).last;

  /// اسم ملف آمن داخل مجلد الصور: حروف وأرقام ونقطة وشرطة بس، وما يكون نقاط بس (. أو ..).
  static String _safeName(String name) {
    final s = name.replaceAll(RegExp(r'[^\w.\-]'), '_');
    return RegExp(r'^\.*$').hasMatch(s) ? '_$s' : s;
  }
}

class BackupError implements Exception {
  const BackupError(this.message);
  final String message;
  @override
  String toString() => message;
}
