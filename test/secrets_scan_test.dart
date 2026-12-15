// القاعدة 1 و3: ولا مفتاح ولا كلمة مرور ولا ملف أسرار في المستودع.
//
// يفحص كل ملف في git (والملفات الجديدة اللي مو متجاهلة) مع كل `flutter test`.
// قبل أي رفع يُنصح بفحص التاريخ كامل:
//   SCAN_HISTORY=1 flutter test test/secrets_scan_test.dart
//
// الفشل يذكر الملف والسطر ونوع النمط بس — ما يطبع القيمة نفسها.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final patterns = <String, RegExp>{
  'AWS access key': RegExp(r'\b(?:AKIA|ASIA)[0-9A-Z]{16}\b'),
  'Private key (PEM)': RegExp(r'-----BEGIN (?:[A-Z]+ )?PRIVATE KEY-----'),
  'GCP service account': RegExp(r'"type"\s*:\s*"service_account"'),
  'private_key_id': RegExp(r'"private_key_id"\s*:\s*"[0-9a-f]{40}"'),
  'Google API key': RegExp(r'AIza[0-9A-Za-z_\-]{35}'),
  'GitHub token': RegExp(r'\b(?:ghp|gho|ghu|ghs|ghr)_[0-9A-Za-z]{36}\b|\bgithub_pat_[0-9A-Za-z_]{22,}'),
  'Slack token': RegExp(r'\bxox[baprs]-[0-9A-Za-z\-]{10,}'),
  'FCM legacy key': RegExp(r'\bAAAA[0-9A-Za-z_\-]{7}:[0-9A-Za-z_\-]{140}'),
  'JWT': RegExp(r'\beyJ[0-9A-Za-z_\-]{10,}\.eyJ[0-9A-Za-z_\-]{10,}\.[0-9A-Za-z_\-]{20,}'),
  'Google OAuth token': RegExp(r'\bya29\.[0-9A-Za-z_\-]{30,}'),
  'Stripe-style key': RegExp(r'\b(?:sk|rk)_(?:live|test)_[0-9A-Za-z]{16,}'),
  'SECRET/API_KEY=hex': RegExp(r'''\b(?:[A-Z0-9_]*SECRET[A-Z0-9_]*|[A-Z0-9_]*API_KEY)\s*[=:]\s*["']?[0-9a-fA-F]{32,}'''),
  'Keystore password': RegExp(r'^\s*(?:storePassword|keyPassword)\s*=\s*(?!keyProps|System\.|"?\$)[^\s()]{6,}\s*$', multiLine: true),
  'Android keystore (base64)': RegExp(r'/u3\+7QAAAA'),
};

/// ملفات ممنوعة بالاسم (مفاتيح التوقيع وملفات Firebase وملفات البيئة).
final forbiddenName = RegExp(
  r'(^|/)\.env(\.(local|production|staging|prod|dev|development))?$'
  r'|\.(pem|p8|p12|pfx|jks|keystore|mobileprovision)$'
  r'|(^|/)key\.properties$'
  r'|(^|/)google-services\.json$|(^|/)GoogleService-Info\.plist$'
  r'|service[-_]?account[^/]*\.json$',
);

/// مفاتيح Firebase للعميل مو سرية (تنحط في lib/data/firebase_config.dart والحماية في firestore.rules)،
/// فنمط «Google API key» مسموح في هذا الملف بس.
const googleKeyAllowedIn = {'lib/data/firebase_config.dart'};

List<String> scanText(String path, String text) {
  final hits = <String>[];
  final lines = const LineSplitter().convert(text);
  for (final e in patterns.entries) {
    if (e.key == 'Google API key' && googleKeyAllowedIn.contains(path.replaceFirst(RegExp(r'@[0-9a-f]{7}$'), ''))) continue; // في التاريخ المسار ينتهي برقم النسخة
    for (var i = 0; i < lines.length; i++) {
      if (e.value.hasMatch(lines[i])) hits.add('$path:${i + 1} (${e.key})');
    }
  }
  return hits;
}

bool isBinary(List<int> bytes) => bytes.take(8000).contains(0);

String git(List<String> args) {
  final r = Process.runSync('git', args, stdoutEncoding: utf8);
  if (r.exitCode != 0) throw StateError('git ${args.join(' ')}: ${r.stderr}');
  return r.stdout as String;
}

void main() {
  test('الأنماط تمسك العينات (فحص ذاتي)', () {
    // العينات تنبني وقت التشغيل عشان الملف نفسه ما ينمسك.
    final samples = {
      'AWS access key': 'AKIA${'A' * 16}',
      'Google API key': 'AIza${'x' * 35}',
      'GitHub token': 'ghp_${'a' * 36}',
      'Private key (PEM)': '-----BEGIN ${'RSA '}PRIVATE KEY-----',
      'Keystore password': '${'store'}Password=abcdefgh',
      'Android keystore (base64)': '/u3+${'7QAAAA'}IAAAAB',
    };
    for (final e in samples.entries) {
      expect(patterns[e.key]!.hasMatch(e.value), isTrue, reason: e.key);
    }
    expect(forbiddenName.hasMatch('android/key.properties'), isTrue);
    expect(forbiddenName.hasMatch('damani-upload.jks'), isTrue);
    expect(forbiddenName.hasMatch('android/app/google-services.json'), isTrue);
    expect(forbiddenName.hasMatch('lib/data/firebase_config.dart'), isFalse);
    // مفتاح Firebase العام مسموح في ملفه بس (الحالي وفي التاريخ)، وأي ملف ثاني ينمسك
    final google = samples['Google API key']!;
    expect(scanText('lib/data/firebase_config.dart@002285a', google), isEmpty);
    expect(scanText('lib/main.dart@002285a', google), hasLength(1));
    expect(scanText('lib/data/firebase_config.dart@002285a', samples['AWS access key']!), hasLength(1));
  });

  test('ما فيه أسرار في ملفات المستودع', () {
    final files = git(['ls-files', '-z', '--cached', '--others', '--exclude-standard']).split('\x00').where((f) => f.isNotEmpty && File(f).existsSync());
    final hits = <String>[];
    for (final f in files) {
      if (forbiddenName.hasMatch(f)) {
        hits.add('$f (ملف ممنوع)');
        continue;
      }
      final bytes = File(f).readAsBytesSync();
      if (isBinary(bytes)) continue;
      hits.addAll(scanText(f, utf8.decode(bytes, allowMalformed: true)));
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  test('ما فيه أسرار في تاريخ git كامل (SCAN_HISTORY=1)', () {
    final hits = <String>[];
    // أسماء الملفات في كل الـ commits
    for (final name in git(['log', '--all', '--name-only', '--pretty=format:']).split('\n').toSet()) {
      if (name.isNotEmpty && forbiddenName.hasMatch(name)) hits.add('$name (ملف ممنوع في التاريخ)');
    }
    // رسائل الـ commits
    hits.addAll(scanText('commit messages', git(['log', '--all', '--format=%B'])));
    // محتوى كل نسخة ملف في التاريخ
    final objects = git(['rev-list', '--objects', '--all']).split('\n');
    for (final line in objects) {
      final parts = line.split(' ');
      if (parts.length < 2) continue;
      final sha = parts[0], path = parts.sublist(1).join(' ');
      if (git(['cat-file', '-t', sha]).trim() != 'blob') continue;
      final r = Process.runSync('git', ['cat-file', 'blob', sha], stdoutEncoding: null);
      final bytes = r.stdout as List<int>;
      if (isBinary(bytes)) continue;
      hits.addAll(scanText('$path@${sha.substring(0, 7)}', utf8.decode(bytes, allowMalformed: true)));
    }
    expect(hits, isEmpty, reason: hits.join('\n'));
  }, skip: Platform.environment['SCAN_HISTORY'] == '1' ? false : 'شغّله بـ SCAN_HISTORY=1 قبل الرفع');
}
