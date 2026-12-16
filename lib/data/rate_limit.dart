import 'lang.dart';

/// حد للطلبات على الجوال (القاعدة 15): يمنع الضغط المتكرر على الدخول والتسجيل والرسائل والمزامنة.
///
/// هذا خط الدفاع الأول عشان التطبيق نفسه ما يغرق السيرفر (لو علّق زر أو أحد ضغط بسرعة).
/// الحماية الحقيقية على السيرفر: حدود Firebase Auth المدمجة، وحد الكتابة لكل مستند في firestore.rules.
class RateLimiter {
  RateLimiter({required this.max, required this.window, DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final int max;
  final Duration window;
  final DateTime Function() _clock;
  final List<DateTime> _hits = [];

  /// كم لازم ينتظر قبل المحاولة الجاية (null = مسموح الحين).
  Duration? get wait {
    final now = _clock();
    _hits.removeWhere((t) => now.difference(t) >= window);
    if (_hits.length < max) return null;
    return window - now.difference(_hits.first);
  }

  /// يسجّل محاولة لو مسموحة، ويرمي [RateLimited] لو تعدّى الحد.
  void hit() {
    final w = wait;
    if (w != null) throw RateLimited(w);
    _hits.add(_clock());
  }

  void reset() => _hits.clear();
}

class RateLimited implements Exception {
  const RateLimited(this.wait);
  final Duration wait;

  /// «حاول بعد دقيقتين» بصيغة مفهومة.
  String get message {
    final s = wait.inSeconds + 1;
    if (s < 60) return tr('محاولات كثيرة، حاول بعد $s ثانية', 'Too many attempts. Try again in ${nEn(s, 'second')}.');
    final m = (s / 60).ceil();
    return tr('محاولات كثيرة، حاول بعد ${m == 1 ? 'دقيقة' : m == 2 ? 'دقيقتين' : '$m دقائق'}', 'Too many attempts. Try again in ${nEn(m, 'minute')}.');
  }

  @override
  String toString() => 'RateLimited(${wait.inSeconds}s)';
}

/// الحدود المستخدمة في التطبيق (مكان واحد عشان تنراجع وتنختبر).
class Limits {
  Limits._();
  static final signIn = RateLimiter(max: 5, window: const Duration(minutes: 5));
  static final signUp = RateLimiter(max: 3, window: const Duration(minutes: 10));
  static final resetPassword = RateLimiter(max: 3, window: const Duration(hours: 1));
  static final verifyEmail = RateLimiter(max: 3, window: const Duration(hours: 1));
  static final manualSync = RateLimiter(max: 3, window: const Duration(minutes: 1));
  static final claims = RateLimiter(max: 5, window: const Duration(minutes: 10));

  /// سقف رفع الصور في اليوم (القاعدة 16: حد للصرف على S3).
  static final imageUploads = RateLimiter(max: 300, window: const Duration(days: 1));

  /// البحث في الإيميل (Gmail أو نص ملصوق).
  static final emailImport = RateLimiter(max: 5, window: const Duration(minutes: 10));

  /// زر «جرّب التنبيه».
  static final testNotice = RateLimiter(max: 3, window: const Duration(minutes: 1));

  static void resetAll() {
    for (final l in [signIn, signUp, resetPassword, verifyEmail, manualSync, claims, imageUploads, emailImport, testNotice]) {
      l.reset();
    }
  }
}
