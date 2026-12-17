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
      final r = await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'application/json')], subject: tr('نسخة احتياطية من ضماني', 'Damani backup')));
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
      if ((f.lengthSync() ?? await f.length() ?? 0) > maxBytes) throw BackupError(_tooBig);
      return await restoreBytes(await readLimited(f.readAsByteStream()));
    } on BackupError {
      rethrow;
    } catch (e) {
      debugPrint('Backup.import failed: ${e.runtimeType}');
      throw BackupError(tr('ما قدرنا نقرأ الملف', 'We couldn’t read the file'));
    } finally {
      await Device.cleanTemp(); // منتقي الملفات ينسخ الملف للملفات المؤقتة
    }
  }

  static String get _tooBig => tr('الملف كبير جدًا', 'The file is too large');
  static String get _notOurs => tr('الملف مو نسخة احتياطية من ضماني', 'This file isn’t a Damani backup');

  /// يقرا الملف جزء جزء ويوقف أول ما يتعدى الحد (بعض الملفات ما يقول النظام كم حجمها).
  @visibleForTesting
  static Future<Uint8List> readLimited(Stream<List<int>> chunks, {int max = maxBytes}) async {
    final out = BytesBuilder(copy: false);
    await for (final c in chunks) {
      out.add(c);
      if (out.length > max) throw BackupError(_tooBig);
    }
    return out.takeBytes();
  }

  /// يرجّع نسخة من محتوى الملف. أي ملف ثاني (صورة، PDF) يرجّع رسالة مفهومة.
  static Future<int> restoreBytes(List<int> bytes) async {
    final String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      throw BackupError(_notOurs);
    }
    return restore(text);
  }

  /// يرجّع نسخة من نصها (JSON).
  static Future<int> restore(String text) async {
    Map<String, dynamic> j;
    try {
      j = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      throw BackupError(_notOurs);
    }
    final version = j['version'] ?? 0;
    if (j['app'] != _app || j['products'] is! List || version is! num) throw BackupError(_notOurs);
    if (version > _version) throw BackupError(tr('النسخة من إصدار أحدث، حدّث التطبيق أول', 'This backup is from a newer version. Update the app first.'));

    // نتأكد من الملف كامل قبل ما نكتب أي شي على الجوال (ملف معدّل ما يقدر يخرّب التطبيق)
    final problem = validate(j);
    if (problem != null) throw BackupError(tr('الملف تالف أو ناقص ($problem)', 'The file is damaged or incomplete ($problem)'));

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
      throw BackupError(tr('صور النسخة تالفة', 'The photos in this backup are damaged'));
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
        throw BackupError(tr('ما قدرنا نحفظ صور النسخة', 'We couldn’t save the photos from this backup'));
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
      throw BackupError(tr('الملف تالف أو ناقص', 'The file is damaged or incomplete'));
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
    if (products is! List || products.length > 20000) return tr('الفواتير', 'invoices');
    final ids = <String>{};
    for (final p in products) {
      if (p is! Map) return tr('فاتورة', 'invoice');
      final id = p['id'];
      if (id is! String || !_productId.hasMatch(id) || !ids.add(id)) return tr('رقم فاتورة', 'invoice ID');
      if (!str(p['name']) || !str(p['store']) || !str(p['category'])) return tr('نص فاتورة', 'invoice text');
      if (!num_(p['price']) || !num_(p['vat'], nullable: true)) return tr('مبلغ فاتورة', 'invoice amount');
      if (!date(p['purchased']) || !date(p['addedAt'])) return tr('تاريخ فاتورة', 'invoice date');
      if (!int_(p['warrantyMonths'], 600) || !int_(p['returnDays'], 365, nullable: true)) return tr('مدة فاتورة', 'invoice period');
      for (final k in const ['invoiceNo', 'vatNo', 'serial', 'invoiceImage', 'warrantyImage']) {
        if (!str(p[k], nullable: true)) return tr('حقل فاتورة', 'invoice field');
      }
      final r = p['reminders'];
      if (r != null && (r is! List || r.length > 10 || r.any((x) => x is! int || x < 0 || x > 365))) return tr('تذكيرات', 'reminders');
      if (p['fromQr'] != null && p['fromQr'] is! bool) return tr('حقل فاتورة', 'invoice field');
    }
    final claims = j['claims'] ?? const [];
    if (claims is! List || claims.length > 20000) return tr('طلبات الضمان', 'warranty requests');
    final claimIds = <String>{};
    for (final c in claims) {
      if (c is! Map) return tr('طلب ضمان', 'warranty request');
      final id = c['id'];
      if (id is! String || !_claimId.hasMatch(id) || !claimIds.add(id)) return tr('رقم طلب', 'request ID');
      if (c['productId'] is! String || !_productId.hasMatch(c['productId'] as String)) return tr('رقم طلب', 'request ID');
      if (!str(c['issue']) || !str(c['description'], max: 5000) || !str(c['via'])) return tr('نص طلب', 'request text');
      if (!date(c['createdAt']) || !int_(c['stage'], claimStages.length - 1, nullable: true)) return tr('حالة طلب', 'request status');
      if (!strList(c['images'], 50)) return tr('صور طلب', 'request photos');
    }
    // المصاريف ما كانت تنفحص: ملف فيه مصروف غلط كان يبدّل فواتيرك وبعدها يوقف بنص الطريق
    final expenses = j['expenses'] ?? const [];
    if (expenses is! List || expenses.length > 50000) return tr('المصاريف', 'expenses');
    final expenseIds = <String>{};
    for (final e in expenses) {
      if (e is! Map) return tr('مصروف', 'expense');
      final id = e['id'], amount = e['amount'];
      if (id is! String || !_productId.hasMatch(id) || !expenseIds.add(id)) return tr('رقم مصروف', 'expense ID');
      if (amount is! num || !amount.isFinite || amount <= 0 || amount > Expense.maxAmount) return tr('مبلغ مصروف', 'expense amount');
      if (!str(e['merchant']) || !str(e['category'], nullable: true) || !str(e['source'], nullable: true)) return tr('نص مصروف', 'expense text');
      if (!date(e['date'])) return tr('تاريخ مصروف', 'expense date');
    }
    final documents = j['documents'] ?? const [];
    if (documents is! List || documents.length > 1000) return tr('الوثائق', 'documents');
    final docIds = <String>{};
    for (final d in documents) {
      if (d is! Map || !OfficialDoc.kinds.contains(d['kind']) || !date(d['expires'])) return tr('وثيقة', 'document');
      final id = d['id'];
      if (id is! String || !_productId.hasMatch(id) || !docIds.add(id)) return tr('رقم وثيقة', 'document ID');
    }
    final files = j['files'];
    if (files != null && (files is! Map || files.length > maxFiles || files.entries.any((e) => e.key is! String || (e.key as String).length > 200 || e.value is! String))) return tr('الصور', 'photos');
    final user = j['user'];
    if (user != null && (user is! Map || !str(user['name'], nullable: true, max: 500))) return tr('الاسم', 'name');
    if (user is Map && user['budget'] != null && !AppStore.validBudget(user['budget'])) return tr('الميزانية', 'budget');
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
