// القاعدة 17 و18: كل مكتبة نسختها مثبّتة بالضبط، وتطابق pubspec.lock، ولها سبب، ومستخدمة فعلًا.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// سبب كل مكتبة (لازم يطابق pubspec.yaml — إضافة مكتبة بدون سبب هنا تفشّل الاختبار).
const reasons = {
  'cloud_firestore': 'الحفظ السحابي',
  'file_picker': 'استرجاع النسخة الاحتياطية',
  'firebase_auth': 'الحساب',
  'firebase_core': 'تشغيل Firebase',
  'firebase_storage': 'نسخة صور الفواتير',
      'google_sign_in': 'استيراد الفواتير من Gmail',
  'flutter_local_notifications': 'تنبيهات الضمان',
  'flutter_timezone': 'المنطقة الزمنية للتنبيهات',
  'image_picker': 'صورة الفاتورة',
  'local_auth': 'قفل البصمة',
  'mobile_scanner': 'مسح QR',
  'path_provider': 'مكان الملفات',
  'qr_flutter': 'عرض QR',
  'share_plus': 'مشاركة النسخة الاحتياطية',
  'shared_preferences': 'الحفظ على الجوال',
  'timezone': 'جدولة التنبيهات',
  'url_launcher': 'واتساب والبريد',
  'flutter_lints': 'قواعد التحليل',
  'fake_cloud_firestore': 'اختبارات المزامنة',
  'firebase_auth_mocks': 'اختبارات المزامنة',
};

final exactVersion = RegExp(r'^\d+\.\d+\.\d+(?:\+[0-9A-Za-z.]+)?$');

/// يقرأ المكتبات (غير SDK) من قسمي dependencies و dev_dependencies.
Map<String, String> pinned(String pubspec) {
  final out = <String, String>{};
  String? section;
  for (final line in pubspec.split('\n')) {
    if (RegExp(r'^\S').hasMatch(line)) section = line.trim();
    if (section != 'dependencies:' && section != 'dev_dependencies:') continue;
    final m = RegExp(r'^  ([a-z0-9_]+):\s*(\S.*)?$').firstMatch(line);
    if (m == null) continue;
    final value = (m.group(2) ?? '').trim();
    if (value.isEmpty) continue; // flutter: sdk: flutter
    out[m.group(1)!] = value;
  }
  return out;
}

String? lockVersion(String lock, String name) {
  final m = RegExp('^  $name:\\n(?:    .*\\n)*?    version: "([^"]+)"', multiLine: true).firstMatch(lock);
  return m?.group(1);
}

String sources() {
  final b = StringBuffer();
  for (final dir in ['lib', 'test']) {
    for (final f in Directory(dir).listSync(recursive: true).whereType<File>()) {
      if (f.path.endsWith('.dart')) b.writeln(f.readAsStringSync());
    }
  }
  b.writeln(File('analysis_options.yaml').readAsStringSync());
  return b.toString();
}

void main() {
  final pubspec = File('pubspec.yaml').readAsStringSync();
  final lock = File('pubspec.lock').readAsStringSync();
  final deps = pinned(pubspec);

  test('كل مكتبة لها سبب، وما فيه أسباب لمكتبات انشالت', () {
    expect(deps.keys.toSet(), reasons.keys.toSet());
  });

  test('النسخ مثبّتة بالضبط (بدون ^ أو ~ أو نطاق)', () {
    for (final e in deps.entries) {
      expect(exactVersion.hasMatch(e.value), isTrue, reason: '${e.key}: ${e.value}');
    }
  });

  test('النسخة في pubspec نفس اللي في pubspec.lock', () {
    for (final e in deps.entries) {
      expect(lockVersion(lock, e.key), e.value, reason: e.key);
    }
  });

  test('كل مكتبة مستخدمة (القاعدة 18)', () {
    final code = sources();
    for (final name in deps.keys) {
      expect(code.contains('package:$name/'), isTrue, reason: '$name مو مستخدمة — شيلها');
    }
  });
}
