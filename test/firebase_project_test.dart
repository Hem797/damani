// كل المشروع على نفس مشروع Firebase (damani-sa)، والمعرّفات القديمة (qu) ما ترجع.
import 'dart:convert';
import 'dart:io';

import 'package:damani/data/firebase_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String p) => File(p).readAsStringSync();

  test('مشروع Firebase واحد في التطبيق والرفع وسيرفر الصور', () {
    expect((jsonDecode(read('.firebaserc')) as Map)['projects']['default'], FirebaseConfig.projectId);
    expect(read('aws/template.yaml'), contains('Default: ${FirebaseConfig.projectId}\n'));
    expect(FirebaseConfig.androidAppId, contains(':${FirebaseConfig.messagingSenderId}:android:'));
    expect(FirebaseConfig.iosAppId, contains(':${FirebaseConfig.messagingSenderId}:ios:'));
  });

  test('نفس المعرّف في أندرويد والآيفون وصفحة المتجر، وبدون qu', () {
    expect(read('android/app/build.gradle.kts'), contains('applicationId = "${FirebaseConfig.iosBundleId}"'));
    expect(read('ios/Runner.xcodeproj/project.pbxproj'), contains('PRODUCT_BUNDLE_IDENTIFIER = ${FirebaseConfig.iosBundleId};'));
    for (final f in ['lib/data/firebase_config.dart', 'android/app/build.gradle.kts', 'ios/Runner.xcodeproj/project.pbxproj', 'store/listing.md']) {
      expect(read(f), isNot(matches(RegExp(r'damani-qu|edu\.qu'))), reason: f);
    }
  });
}
