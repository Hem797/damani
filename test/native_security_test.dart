// إعدادات الأمان في أندرويد وiOS (القاعدة 8 و12): تنفحص كنص عشان أي تعديل يكسرها يطيّح الاختبار.
import 'dart:io';

import 'package:damani/data/image_backup.dart';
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

    test('فتح التطبيق من القائمة الأخيرة ما يسجّل نفس رسالة البنك مرتين', () {
      expect(read('android/app/src/main/kotlin/sa/edu/qu/damani/MainActivity.kt'), contains('Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return'));
    });

    test('Gradle ينفحص ببصمته قبل ما يشتغل (ملف مبدّل ينرفض)', () {
      final w = read('android/gradle/wrapper/gradle-wrapper.properties');
      expect(w, contains(r'distributionUrl=https\://services.gradle.org/'));
      expect(w, matches(RegExp(r'^distributionSha256Sum=[0-9a-f]{64}$', multiLine: true)));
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

    test('إفصاح الخصوصية (PrivacyInfo): داخل التطبيق، وفيه كل اللي نجمعه بس، وبدون تتبع', () {
      final privacy = read('ios/Runner/PrivacyInfo.xcprivacy');
      expect('PrivacyInfo.xcprivacy in Resources'.allMatches(read('ios/Runner.xcodeproj/project.pbxproj')).length, 2);
      expect(privacy, matches(RegExp(r'<key>NSPrivacyTracking</key>\s*<false/>')));
      expect(RegExp(r'<key>NSPrivacyCollectedDataTypeTracking</key>\s*<true/>').hasMatch(privacy), isFalse);
      final types = RegExp(r'<key>NSPrivacyCollectedDataType</key>\s*<string>NSPrivacyCollectedDataType(\w+)</string>').allMatches(privacy).map((m) => m.group(1)).toSet();
      expect(types, {
        'Name', 'EmailAddress', 'UserID', 'PurchaseHistory', 'OtherFinancialInfo', 'OtherUserContent',
        if (S3Config.configured) 'PhotosorVideos', // شغّلت نسخة الصور؟ الخطوة 9 في aws/README.md
      });
      expect('Amazon S3'.allMatches(read('PRIVACY.md')).length, S3Config.configured ? greaterThanOrEqualTo(2) : 0, reason: 'السياسة لازم تقول الصدق عن الصور (عربي وإنجليزي)');
    });

    test('أندرويد: قارئ QR ما يرسل قياسات لـ Google (السياسة تقول: بدون تحليلات)', () {
      expect(read('android/app/src/main/AndroidManifest.xml'), contains('datatransport.cct.CctBackendFactory" tools:node="remove"'));
    });

    test('شروط أبل 2.3.10: النص اللي يطلع للمستخدم ووصف المتجر ما يذكرون نظام جوال ثاني', () {
      final other = RegExp(r"(?:tr\(|Text\()[^\n]*(?:أندرويد|اندرويد|\bAndroid\b(?!\())");
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        for (final line in f.readAsLinesSync()) {
          if (line.trimLeft().startsWith('//') || line.contains('AndroidNotificationDetails(')) continue;
          expect(other.hasMatch(line), isFalse, reason: '${f.path}: $line');
        }
      }
      for (final block in RegExp(r'```\n([\s\S]*?)```').allMatches(read('store/listing.md'))) {
        expect(RegExp('أندرويد|اندرويد|android', caseSensitive: false).hasMatch(block.group(1)!), isFalse, reason: block.group(1)!);
      }
    });

    test('الخصوصية تقول الصدق عن رسائل البنك في أندرويد (عربي وإنجليزي)', () {
      final policy = read('PRIVACY.md');
      expect(policy, contains('التسجيل التلقائي'));
      expect(policy, contains('automatic logging'));
      expect(policy, contains('# طلب حذف الحساب'));
      expect(policy, contains('# Request account deletion'));
      expect(read('lib/screens/auth_screens.dart'), contains('If you turn on automatic logging and agree, it reads new SMS messages only'));
    });

    test('ما فيه أذونات ما نحتاجها (الموقع والتتبع والميكروفون وجهات الاتصال)', () {
      for (final key in ['NSLocationAlwaysAndWhenInUseUsageDescription', 'NSLocationWhenInUseUsageDescription', 'NSUserTrackingUsageDescription', 'NSMicrophoneUsageDescription', 'NSContactsUsageDescription']) {
        expect(plist, isNot(contains('<key>$key</key>')), reason: key);
      }
    });
  });

  group('صندوق رسائل البنك (Swift و Kotlin و Dart)', () {
    final swift = read('ios/Runner/BankMessageIntent.swift');
    const dir = 'android/app/src/main/kotlin/sa/edu/qu/damani';
    final kotlin = ['BankInbox.kt', 'BankSmsReceiver.kt', 'MainActivity.kt'].map((f) => read('$dir/$f')).join('\n');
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

    // الأنماط الثلاثة مكتوبة كنص خام في كل لغة، فنقدر نقارنها حرف بحرف ونشغّلها هنا.
    String pattern(String source, String name, String open, String close) {
      final from = source.indexOf(open, source.indexOf(RegExp('(?:val|let|final) _?$name =')));
      return source.substring(from + open.length, source.indexOf(close, from + open.length));
    }

    test('فلتر الشراء ورموز التحقق متطابق بالحرف في الثلاثة', () {
      for (final name in ['ignore', 'purchase']) {
        final d = pattern(dart, name, "r'", "'");
        expect(d.length, greaterThan(50));
        expect(pattern(swift, name, '#"', '"#'), d, reason: 'Swift $name');
        expect(pattern(kotlin, name, '"""', '"""'), d, reason: 'Kotlin $name');
      }
    });

    test('أندرويد: رسالة البنك تنقبل، والإعلان والناس ورمز التحقق ينتركون', () {
      RegExp re(String name) => RegExp(pattern(kotlin, name, '"""', '"""'), caseSensitive: false, unicode: false);
      bool accepts(String sender, String body) {
        if (!RegExp(r'[A-Za-z\u0600-\u06FF]').hasMatch(sender) || sender.toUpperCase().endsWith('-AD')) return false;
        if (re('ignore').hasMatch(body) || !re('purchase').hasMatch(body) || !RegExp(r'\d').hasMatch(body)) return false;
        return re('bankSender').hasMatch(sender) || (re('card').hasMatch(body) && !re('promo').hasMatch(body));
      }

      const buy = 'شراء عبر نقاط البيع\nبطاقة: مدى ***1111\nمبلغ: SAR 45.50\nلدى: BINDAWOOD';
      for (final bank in ['AlRajhiBank', 'SNB-AlAhli', 'RiyadBank', 'alinma', 'SAB', 'ANB', 'BankAlbilad', 'STC Pay', 'stcpay', 'urpay', 'D360', 'بنك البلاد']) {
        expect(accepts(bank, 'تم الدفع بمبلغ 25.00 ريال لـ HUNGERSTATION'), isTrue, reason: bank);
      }
      expect(accepts('NEWWALLET', buy), isTrue, reason: 'بنك ما نعرف اسمه، بس الرسالة عملية بطاقة');
      expect(accepts('+966500000000', buy), isFalse, reason: 'رقم جوال');
      expect(accepts('STORE-AD', buy), isFalse, reason: 'إعلان');
      expect(accepts('NOON', 'وفر 50 ريال عند شراء منتجين، كود SAVE50'), isFalse);
      expect(accepts('JARIR', 'خصم 30% على شراء أي جهاز ببطاقة مدى'), isFalse);
      expect(accepts('SMSA', 'شحنتك وصلت، الدفع 35 ريال عند الاستلام'), isFalse);
      expect(accepts('AlRajhiBank', 'رمز التحقق: 123456 لعملية شراء بمبلغ 300 ريال'), isFalse);
      expect(accepts('AlRajhiBank', 'حوالة واردة بمبلغ 500 ريال'), isFalse);
      // والكود يستخدمها فعلًا بنفس الترتيب
      expect(kotlin, contains('if (!BankSmsFilter.accepts('));
      expect(kotlin, contains('return bankSender.containsMatchIn(sender) || (card.containsMatchIn(text) && !promo.containsMatchIn(text))'));
    });

    test('إذن الرسائل: استقبال بس، والنظام وحده يناديه، وما يشتغل إلا بعد موافقة المستخدم، ويقدر ينشال بمتغير واحد', () {
      final sms = read('android/app/src/autosms/AndroidManifest.xml');
      expect(RegExp(r'uses-permission android:name="([^"]+)"').allMatches(sms).map((m) => m.group(1)), ['android.permission.RECEIVE_SMS']);
      expect(sms, matches(RegExp(r'<receiver[^>]*android:permission="android\.permission\.BROADCAST_SMS"', dotAll: true)));
      expect('android:exported="true"'.allMatches(sms).length, 1);
      final main = read('android/app/src/main/AndroidManifest.xml');
      for (final p in ['READ_SMS', 'RECEIVE_SMS', 'SEND_SMS', 'READ_CALL_LOG']) {
        expect(main, isNot(contains(p)), reason: p);
      }
      expect(read('android/app/build.gradle.kts'), contains('DAMANI_NO_SMS'));
      expect(kotlin, contains('!BankInbox.autoOn(context)) return'));
      expect(kotlin, isNot(contains('Log.')), reason: 'نص الرسالة ما يطلع في السجلات');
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

