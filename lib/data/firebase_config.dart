import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// إعدادات مشروع Firebase (تنسخها من Firebase Console ← Project settings ← Your apps).
/// هذي القيم مو سرية — موجودة داخل أي تطبيق يستخدم Firebase، والحماية الفعلية في
/// قواعد Firestore (`firestore.rules`) اللي تسمح لكل مستخدم يقرأ ويكتب بياناته هو بس.
///
/// إذا تركتها فاضية، التطبيق يشتغل بدون حساب (على الجوال فقط).
class FirebaseConfig {
  FirebaseConfig._();

  static const projectId = 'damani-sa';
  static const messagingSenderId = '917797450679';
  static const storageBucket = 'damani-sa.firebasestorage.app';

  /// Firebase يحط هذا المفتاح في روابط الإيميل (التأكيد و«نسيت كلمة المرور») وتنفتح في المتصفح:
  /// لا تقيّده بتطبيق أندرويد بس في Google Cloud، وإلا الروابط توقف.
  static const androidApiKey = 'AIzaSyCp2kJyeGFbhkSoOQ_cPDgDKdcn6eAY6g0';
  static const androidAppId = '1:917797450679:android:73018cfd3b8748b2e5ae32';

  static const iosApiKey = 'AIzaSyAmmEVUeTZs3PdgN7gFVGLs0WPoU_25i0c';
  static const iosAppId = '1:917797450679:ios:5e6a19f46a43b7dae5ae32';
  static const iosBundleId = 'com.damani.app';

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
