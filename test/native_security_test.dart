// إعدادات الأمان في أندرويد وiOS (القاعدة 8 و12): تنفحص كنص عشان أي تعديل يكسرها يطيّح الاختبار.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const domains = ['root', 'file', 'database', 'sharedpref', 'external', 'device_root', 'device_file', 'device_database', 'device_sharedpref'];

String read(String path) => File(path).readAsStringSync();

void main() {
  group('أندرويد', () {
    final manifest = read('android/app/src/main/AndroidManifest.xml');
    final app = RegExp(r'<application\b[^>]*>', dotAll: true).firstMatch(manifest)!.group(0)!;

    test('النسخ الاحتياطي التلقائي مطفي', () {
      expect(app, contains('android:allowBackup="false"'));
      expect(app, contains('android:fullBackupContent="false"'));
      expect(app, contains('android:dataExtractionRules="@xml/data_extraction_rules"'));
    });

    test('قواعد النقل تستبعد النطاقات التسعة في النسختين وما فيها include', () {
      final rules = read('android/app/src/main/res/xml/data_extraction_rules.xml');
      expect(rules.contains('<include'), isFalse);
      for (final section in ['cloud-backup', 'device-transfer']) {
        final body = RegExp('<$section>(.*?)</$section>', dotAll: true).firstMatch(rules)!.group(1)!;
        for (final d in domains) {
          expect(body, contains('<exclude domain="$d" path="." />'), reason: '$section: $d');
        }
      }
    });

    test('ولا manifest ثاني (debug/profile) يرجّع النسخ الاحتياطي أو يسمح بـ HTTP', () {
      for (final dir in Directory('android/app/src').listSync().whereType<Directory>()) {
        final f = File('${dir.path}/AndroidManifest.xml');
        if (!f.existsSync()) continue;
        final text = f.readAsStringSync();
        if (!dir.path.endsWith('main')) {
          expect(text, isNot(contains('allowBackup')), reason: f.path);
          expect(text, isNot(contains('dataExtractionRules')), reason: f.path);
          expect(text, isNot(contains('fullBackupContent')), reason: f.path);
        }
        expect(text, isNot(contains('usesCleartextTraffic="true"')), reason: f.path);
        expect(text, isNot(contains('networkSecurityConfig')), reason: f.path);
      }
    });

    test('الأنشطة والمستقبلات: بس الشاشة الرئيسية مكشوفة', () {
      final exported = RegExp(r'<(activity|receiver|service|provider)\b[^>]*android:exported="true"', dotAll: true).allMatches(manifest).toList();
      expect(exported.length, 1);
      expect(exported.single.group(0), contains('.MainActivity'));
    });

    test('توقيع نسخة المتجر من key.properties (مو مرفوع)، والـ release بدونه يرفض إلا بطلب صريح', () {
      final gradle = read('android/app/build.gradle.kts');
      expect(gradle, contains('rootProject.file("key.properties")'));
      expect(gradle, isNot(contains('storePassword = "')));
      expect(gradle, contains('throw GradleException('));
      expect(gradle, contains('DAMANI_ALLOW_DEBUG_SIGNING'));
      expect(read('android/.gitignore'), contains('key.properties'));
    });

    test('بدون روابط عميقة، وصورة قائمة التطبيقات مخفية', () {
      expect(manifest, contains('android:name="flutter_deeplinking_enabled" android:value="false"'));
      final activity = Directory('android/app/src/main/kotlin').listSync(recursive: true).whereType<File>().firstWhere((f) => f.path.endsWith('MainActivity.kt')).readAsStringSync();
      expect(activity, contains('setRecentsScreenshotEnabled(false)'));
    });

    test('تنبيهات الضمان ما تبيّن التفاصيل على شاشة القفل', () {
      expect(read('lib/data/reminders.dart'), contains('visibility: NotificationVisibility.private'));
    });
  });

  group('iOS', () {
    final plist = read('ios/Runner/Info.plist');

    test('ATS على الافتراضي: ما فيه استثناءات HTTP', () {
      for (final key in ['NSAppTransportSecurity', 'NSAllowsArbitraryLoads', 'NSAllowsLocalNetworking', 'NSExceptionDomains', 'NSLocalNetworkUsageDescription', 'NSBonjourServices']) {
        expect(plist, isNot(contains('<key>$key</key>')), reason: key);
      }
    });

    test('بدون روابط عميقة', () {
      expect(plist, matches(RegExp(r'<key>FlutterDeepLinkingEnabled</key>\s*<false/>')));
    });

    test('إقرار التشفير: ما يستخدم تشفير غير معفى', () {
      expect(plist, matches(RegExp(r'<key>ITSAppUsesNonExemptEncryption</key>\s*<false/>')));
    });

    test('كل إذن له سبب مكتوب بالعربي', () {
      for (final key in ['NSCameraUsageDescription', 'NSFaceIDUsageDescription', 'NSPhotoLibraryUsageDescription']) {
        final m = RegExp('<key>$key</key>\\s*<string>([^<]+)</string>').firstMatch(plist);
        expect(m, isNotNull, reason: key);
        expect(RegExp('[\u0600-\u06FF]').hasMatch(m!.group(1)!), isTrue, reason: key);
      }
    });

    test('ما فيه أذونات ما نحتاجها (الموقع والتتبع والميكروفون وجهات الاتصال)', () {
      for (final key in ['NSLocationAlwaysAndWhenInUseUsageDescription', 'NSLocationWhenInUseUsageDescription', 'NSUserTrackingUsageDescription', 'NSMicrophoneUsageDescription', 'NSContactsUsageDescription']) {
        expect(plist, isNot(contains('<key>$key</key>')), reason: key);
      }
    });
  });

  group('صندوق رسائل البنك (Swift و Kotlin و Dart)', () {
    final swift = read('ios/Runner/BankMessageIntent.swift');
    final kotlin = read('android/app/src/main/kotlin/sa/edu/qu/damani/MainActivity.kt');
    final dart = read('lib/data/bank_sms.dart');

    test('نفس المفتاح ونفس الحدود في الثلاثة', () {
      expect(dart, contains("static const key = 'damani.pendingSms'"));
      expect(swift, contains('"flutter.damani.pendingSms"'));
      expect(kotlin, contains('"flutter.damani.pendingSms"'));
      expect(swift, contains('maxPending = 50'));
      expect(kotlin, contains('MAX_PENDING = 50'));
      expect(dart, contains('maxPending = 50'));
      expect(swift, contains('maxLength = 1000'));
      expect(kotlin, contains('MAX_LENGTH = 1000'));
      expect(dart, contains('maxLength = 1000'));
    });

    test('الإجراء ما يفتح التطبيق، ولا يكلّم النت', () {
      expect(swift, contains('openAppWhenRun = false'));
      for (final net in ['URLSession', 'URLRequest', 'http']) {
        expect(swift, isNot(contains(net)), reason: net);
      }
      for (final net in ['HttpURLConnection', 'okhttp', 'URL(']) {
        expect(kotlin, isNot(contains(net)), reason: net);
      }
    });

    test('الملف داخل مشروع Xcode، وأندرويد يقبل نص بس', () {
      final pbx = read('ios/Runner.xcodeproj/project.pbxproj');
      expect('BankMessageIntent.swift in Sources'.allMatches(pbx).length, 2);
      final manifest = read('android/app/src/main/AndroidManifest.xml');
      expect(manifest, contains('android.intent.action.SEND'));
      expect(RegExp(r'android:mimeType="([^"]+)"').allMatches(manifest).map((m) => m.group(1)).toSet(), {'text/plain'});
    });
  });
}

