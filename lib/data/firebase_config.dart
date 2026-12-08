import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// إعدادات مشروع Firebase (تنسخها من Firebase Console ← Project settings ← Your apps).
/// هذي القيم مو سرية — موجودة داخل أي تطبيق يستخدم Firebase، والحماية الفعلية في
/// قواعد Firestore (`firestore.rules`) اللي تسمح لكل مستخدم يقرأ ويكتب بياناته هو بس.
///
/// إذا تركتها فاضية، التطبيق يشتغل بدون حساب (على الجوال فقط).
class FirebaseConfig {
  FirebaseConfig._();

  static const projectId = 'damani-qu';
  static const messagingSenderId = '446806047911';
  static const storageBucket = 'damani-qu.firebasestorage.app';

  static const androidApiKey = 'AIzaSyCD6NkCQpnKdCXYSCne8-rcj_VdNNE-3MI';
  static const androidAppId = '1:446806047911:android:3a6dbf0dba97ac380baf82';

  static const iosApiKey = 'AIzaSyCtv47pDtd8e2Qox2Mp9TZKuc4a7tr8g4s';
  static const iosAppId = '1:446806047911:ios:cded5ad5c0d2fda10baf82';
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
