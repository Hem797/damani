import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'device.dart';
import 'image_backup.dart';
import 'photo_clean.dart';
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
        // الملف يطلع من التطبيق: صوره بدون موقع التصوير (حتى اللي انحفظت قبل ما نبدأ ننظّفها)
        if (f.existsSync()) files[_name(path)] = base64Encode(PhotoClean.clean(await f.readAsBytes()));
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
    } finally {
      await Device.cleanTemp(); // الملف فيه كل فواتيرك بدون قفل: ما نخلي نسخة منه في الملفات المؤقتة
    }
  }

  /// يختار ملف نسخة ويرجّع البيانات. يرجّع عدد الفواتير، أو null إذا ألغى، أو يرمي خطأ مفهوم.
  static Future<int?> import() async {
    try {
      final picked = await FilePicker.pickFiles(type: FileType.any);
      if (picked.isEmpty) return null;
      final f = picked.first;
      if ((f.lengthSync() ?? await f.length() ?? 0) > maxBytes) throw const BackupError(_tooBig);
      return await restoreBytes(await readLimited(f.readAsByteStream()));
    } on BackupError {
      rethrow;
    } catch (e) {
      debugPrint('Backup.import failed: ${e.runtimeType}');
      throw const BackupError('ما قدرنا نقرأ الملف');
    } finally {
      await Device.cleanTemp(); // منتقي الملفات ينسخ الملف للملفات المؤقتة
    }
  }

  static const _tooBig = 'الملف كبير جدًا';
  static const _notOurs = 'الملف مو نسخة احتياطية من ضماني';

  /// يقرا الملف جزء جزء ويوقف أول ما يتعدى الحد (بعض الملفات ما يقول النظام كم حجمها).
  @visibleForTesting
  static Future<Uint8List> readLimited(Stream<List<int>> chunks, {int max = maxBytes}) async {
    final out = BytesBuilder(copy: false);
    await for (final c in chunks) {
      out.add(c);
      if (out.length > max) throw const BackupError(_tooBig);
    }
    return out.takeBytes();
  }

  /// يرجّع نسخة من محتوى الملف. أي ملف ثاني (صورة، PDF) يرجّع رسالة مفهومة.
  static Future<int> restoreBytes(List<int> bytes) async {
    final String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      throw const BackupError(_notOurs);
    }
    return restore(text);
  }

  /// يرجّع نسخة من نصها (JSON).
  static Future<int> restore(String text) async {
    Map<String, dynamic> j;
    try {
      j = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      throw const BackupError(_notOurs);
    }
    final version = j['version'] ?? 0;
    if (j['app'] != _app || j['products'] is! List || version is! num) throw const BackupError(_notOurs);
    if (version > _version) throw const BackupError('النسخة من إصدار أحدث، حدّث التطبيق أول');

    // نتأكد من الملف كامل قبل ما نكتب أي شي على الجوال (ملف معدّل ما يقدر يخرّب التطبيق)
    final problem = validate(j);
    if (problem != null) throw BackupError('الملف تالف أو ناقص ($problem)');

    // نفك الصور كلها في الذاكرة أول، وبعدها نكتبها في مجلد التطبيق ونعدّل مساراتها
    final decoded = <String, List<int>>{};
    final files = (j['files'] as Map?) ?? const {};
    try {
      for (final e in files.entries) {
        final name = _safeName(e.key as String);
        if (!_imageName.hasMatch(name)) continue; // مجلد الصور للصور بس
        decoded[name] = PhotoClean.clean(base64Decode(e.value as String));
      }
    } catch (_) {
      throw const BackupError('صور النسخة تالفة');
    }
    final renamed = <String, String>{};
    if (!kIsWeb && decoded.isNotEmpty) {
      try {
        final folder = await ImageFiles.attachmentsDir();
        for (final e in decoded.entries) {
          final dest = '${folder.path}/${e.key}';
          await File(dest).writeAsBytes(e.value);
          renamed[e.key] = dest;
        }
      } catch (_) {
        throw const BackupError('ما قدرنا نحفظ صور النسخة');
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

  static final _imageName = RegExp(r'\.(jpe?g|png|heic|heif|webp|gif)$', caseSensitive: false);
  static const maxFiles = 2000;
  static final _productId = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
  static final _claimId = _productId;

  /// يفحص شكل النسخة كامل. يرجّع وصف أول مشكلة، أو null إذا سليمة.
  @visibleForTesting
  static String? validate(Map<String, dynamic> j) {
    bool num_(Object? v, {double max = 100000000, bool nullable = false}) => v == null ? nullable : v is num && v.isFinite && v >= 0 && v <= max;
    bool int_(Object? v, int max, {bool nullable = false}) => v == null ? nullable : v is int && v >= 0 && v <= max;
    bool str(Object? v, {bool nullable = false, int max = 2000}) => v == null ? nullable : v is String && v.length <= max;
    bool date(Object? v) => v is String && v.length <= 40 && DateTime.tryParse(v) != null; // والسنة الخيالية ترجع لحدها في fromJson
    bool strList(Object? v, int max) => v == null || (v is List && v.length <= max && v.every((x) => x is String && x.length <= 600));

    final products = j['products'];
    if (products is! List || products.length > 20000) return 'الفواتير';
    final ids = <String>{};
    for (final p in products) {
      if (p is! Map) return 'فاتورة';
      final id = p['id'];
      if (id is! String || !_productId.hasMatch(id) || !ids.add(id)) return 'رقم فاتورة';
      if (!str(p['name']) || !str(p['store']) || !str(p['category'])) return 'نص فاتورة';
      if (!num_(p['price']) || !num_(p['vat'], nullable: true)) return 'مبلغ فاتورة';
      if (!date(p['purchased']) || !date(p['addedAt'])) return 'تاريخ فاتورة';
      if (!int_(p['warrantyMonths'], 600) || !int_(p['returnDays'], 365, nullable: true)) return 'مدة فاتورة';
      for (final k in const ['invoiceNo', 'vatNo', 'serial', 'invoiceImage', 'warrantyImage']) {
        if (!str(p[k], nullable: true)) return 'حقل فاتورة';
      }
      final r = p['reminders'];
      if (r != null && (r is! List || r.length > 10 || r.any((x) => x is! int || x < 0 || x > 365))) return 'تذكيرات';
      if (p['fromQr'] != null && p['fromQr'] is! bool) return 'حقل فاتورة';
    }
    final claims = j['claims'] ?? const [];
    if (claims is! List || claims.length > 20000) return 'طلبات الضمان';
    final claimIds = <String>{};
    for (final c in claims) {
      if (c is! Map) return 'طلب ضمان';
      final id = c['id'];
      if (id is! String || !_claimId.hasMatch(id) || !claimIds.add(id)) return 'رقم طلب';
      if (c['productId'] is! String || !_productId.hasMatch(c['productId'] as String)) return 'رقم طلب';
      if (!str(c['issue']) || !str(c['description'], max: 5000) || !str(c['via'])) return 'نص طلب';
      if (!date(c['createdAt']) || !int_(c['stage'], claimStages.length - 1, nullable: true)) return 'حالة طلب';
      if (!strList(c['images'], 50)) return 'صور طلب';
    }
    // المصاريف ما كانت تنفحص: ملف فيه مصروف غلط كان يبدّل فواتيرك وبعدها يوقف بنص الطريق
    final expenses = j['expenses'] ?? const [];
    if (expenses is! List || expenses.length > 50000) return 'المصاريف';
    final expenseIds = <String>{};
    for (final e in expenses) {
      if (e is! Map) return 'مصروف';
      final id = e['id'], amount = e['amount'];
      if (id is! String || !_productId.hasMatch(id) || !expenseIds.add(id)) return 'رقم مصروف';
      if (amount is! num || !amount.isFinite || amount <= 0 || amount > Expense.maxAmount) return 'مبلغ مصروف';
      if (!str(e['merchant']) || !str(e['category'], nullable: true) || !str(e['source'], nullable: true)) return 'نص مصروف';
      if (!date(e['date'])) return 'تاريخ مصروف';
    }
    final files = j['files'];
    if (files != null && (files is! Map || files.length > maxFiles || files.entries.any((e) => e.key is! String || (e.key as String).length > 200 || e.value is! String))) return 'الصور';
    final user = j['user'];
    if (user != null && (user is! Map || !str(user['name'], nullable: true, max: 500))) return 'الاسم';
    return null;
  }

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
