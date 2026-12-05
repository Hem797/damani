import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// إعدادات مشروع Firebase (تنسخها من Firebase Console ← Project settings ← Your apps).
/// هذي القيم مو سرية — موجودة داخل أي تطبيق يستخدم Firebase، والحماية الفعلية في
/// قواعد Firestore (`firestore.rules`) اللي تسمح لكل مستخدم يقرأ ويكتب بياناته هو بس.
///
/// إذا تركتها فاضية، التطبيق يشتغل بدون حساب (على الجوال فقط).
class FirebaseConfig {
  FirebaseConfig._();

  static const projectId = '';
  static const messagingSenderId = '';
  static const storageBucket = '';

  static const androidApiKey = '';
  static const androidAppId = '';

  static const iosApiKey = '';
  static const iosAppId = '';
  static const iosBundleId = 'sa.edu.qu.damani';

  static const webApiKey = '';
  static const webAppId = '';
  static const authDomain = '';

  static FirebaseOptions? get options {
    if (projectId.isEmpty) return null;
    if (kIsWeb) {
      if (webAppId.isEmpty) return null;
      return const FirebaseOptions(apiKey: webApiKey, appId: webAppId, messagingSenderId: messagingSenderId, projectId: projectId, authDomain: authDomain, storageBucket: storageBucket);
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        if (androidAppId.isEmpty) return null;
        return const FirebaseOptions(apiKey: androidApiKey, appId: androidAppId, messagingSenderId: messagingSenderId, projectId: projectId, storageBucket: storageBucket);
      case TargetPlatform.iOS:
        if (iosAppId.isEmpty) return null;
        return const FirebaseOptions(apiKey: iosApiKey, appId: iosAppId, messagingSenderId: messagingSenderId, projectId: projectId, storageBucket: storageBucket, iosBundleId: iosBundleId);
      default:
        return null;
    }
  }
}
