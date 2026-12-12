import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'firebase_config.dart';
import 'rate_limit.dart';
import 'store.dart';
import 'text_clean.dart';

/// نتيجة الحفظ: [synced] السيرفر أكّد إنه وصل، [pending] انحفظ على الجوال وبيرتفع أول ما يرجع النت،
/// [local] على الجوال بس (بدون حساب أو بيانات تجريبية).
enum SaveResult { synced, pending, local }

/// الحساب والحفظ السحابي (Firebase): تسجيل بالإيميل، ومزامنة الفواتير وطلبات الضمان.
///
/// البيانات محفوظة في `users/{uid}/products` و `users/{uid}/claims`،
/// وقواعد Firestore تمنع أي أحد غير صاحب الحساب من قراءتها أو تعديلها.
/// الصور تبقى على الجوال (وتنحفظ في ملف النسخة الاحتياطية).
class Cloud extends ChangeNotifier {
  Cloud._();
  static final instance = Cloud._();

  FirebaseAuth? _auth;
  FirebaseFirestore? _db;
  StreamSubscription<User?>? _authSub;
  Timer? _debounce;
  Timer? _retry;
  int _failures = 0;
  Future<bool> _chain = Future.value(true);

  /// أقصى انتظار لرد السيرفر قبل ما نعتبر النت مقطوع (الكتابة تبقى في الطابور وتكمل لحالها لو رجع).
  static const serverTimeout = Duration(seconds: 12);

  /// انتظار متزايد بين المحاولات لما يفشل الرفع (ما نغرق السيرفر لو النت مقطوع أو فيه ضغط).
  static const retryDelays = [Duration(seconds: 5), Duration(seconds: 15), Duration(seconds: 30), Duration(minutes: 1), Duration(minutes: 2), Duration(minutes: 5)];

  /// آخر نسخة وصلت للسحابة (رقم العنصر ← محتواه) عشان نرفع اللي تغيّر بس.
  Map<String, String> _sentProducts = {};
  Map<String, String> _sentClaims = {};
  String? _sentName;

  bool syncing = false;
  DateTime? lastSync;
  String? lastError;

  /// هل Firebase مربوط بالتطبيق؟ (إذا لا، التطبيق يشتغل على الجوال فقط)
  bool get enabled => _auth != null;
  User? get user => _auth?.currentUser;
  bool get signedIn => user != null;

  Future<void> init() async {
    final options = FirebaseConfig.options;
    if (options == null) return;
    try {
      await Firebase.initializeApp(options: options);
      // بدون نسخة Firestore على قرص الجوال: التطبيق عنده نسخته (store)، وكذا ما يبقى شي بعد الخروج.
      FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
      attach(FirebaseAuth.instance, FirebaseFirestore.instance);
    } catch (e) {
      debugPrint('Cloud.init failed: ${e.runtimeType}');
    }
  }

  /// يربط الخدمات (منفصلة عشان الاختبارات تمرر نسخ وهمية).
  @visibleForTesting
  void attach(FirebaseAuth auth, FirebaseFirestore db) {
    _auth = auth;
    _db = db;
    store.removeListener(_onStoreChange);
    store.addListener(_onStoreChange);
    _authSub?.cancel();
    _authSub = auth.authStateChanges().listen((_) => notifyListeners());
    if (signedIn) unawaited(pull());
  }

  // ─────────────────────────────── الحساب ───────────────────────────────

  Future<void> signIn(String email, String password) async {
    final auth = _need();
    Limits.signIn.hit();
    await retryNetwork(() => auth.signInWithEmailAndPassword(email: email.trim(), password: password));
    Limits.signIn.reset(); // دخل صح: نصفّر العداد
    await _afterSignIn();
  }

  Future<void> signUp(String name, String email, String password) async {
    final auth = _need();
    Limits.signUp.hit();
    UserCredential cred;
    try {
      cred = await retryNetwork(() => auth.createUserWithEmailAndPassword(email: email.trim(), password: password));
    } on FirebaseAuthException catch (e) {
      // النت انقطع بعد ما انشأ الحساب وقبل ما يوصلنا الرد: المحاولة الثانية تقول «مسجّل»، فنجرب ندخل بنفس البيانات.
      if (e.code != 'email-already-in-use' || !_retriedSignUp) rethrow;
      cred = await retryNetwork(() => auth.signInWithEmailAndPassword(email: email.trim(), password: password));
    }
    try {
      await cred.user?.updateDisplayName(cleanText(name, max: TextLimits.name));
      await cred.user?.sendEmailVerification();
    } catch (_) {}
    await _afterSignIn(name: name);
  }

  bool _retriedSignUp = false;

  Future<void> resetPassword(String email) async {
    final auth = _need();
    Limits.resetPassword.hit();
    await retryNetwork(() => auth.sendPasswordResetEmail(email: email.trim()));
  }

  /// النت ينقطع بنص الطلب: نعيد المحاولة (بانتظار متزايد) قبل ما نقول للمستخدم، وما ننتظر للأبد.
  Future<T> retryNetwork<T>(Future<T> Function() run, {int tries = 3, Duration timeout = const Duration(seconds: 20)}) async {
    _retriedSignUp = false;
    for (var i = 1;; i++) {
      try {
        return await run().timeout(timeout);
      } on TimeoutException {
        if (i >= tries) throw FirebaseAuthException(code: 'network-request-failed');
      } on FirebaseAuthException catch (e) {
        if (e.code != 'network-request-failed' || i >= tries) rethrow;
      }
      _retriedSignUp = true;
      await Future<void>.delayed(Duration(milliseconds: 600 * i));
    }
  }

  Future<void> signOut() async {
    await flush();
    _retry?.cancel();
    _failures = 0;
    await _auth?.signOut();
    _sentProducts = {};
    _sentClaims = {};
    _sentName = null;
    lastSync = null;
    notifyListeners();
  }

  /// يحذف الحساب وكل بياناته من السحابة (يطلب كلمة المرور للتأكيد).
  Future<void> deleteAccount(String password) async {
    final u = user;
    if (u == null) return;
    await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email ?? '', password: password));
    final doc = _db!.collection('users').doc(u.uid);
    for (final name in const ['products', 'claims']) {
      final snap = await doc.collection(name).get();
      await _commit([for (final d in snap.docs) (b) => b.delete(d.reference)]);
    }
    await doc.delete();
    await u.delete();
    await _auth?.signOut();
    _sentProducts = {};
    _sentClaims = {};
    _sentName = null;
    notifyListeners();
  }

  FirebaseAuth _need() {
    final a = _auth;
    if (a == null) throw StateError('Firebase غير مربوط');
    return a;
  }

  Future<void> _afterSignIn({String? name}) async {
    final u = user!;
    // البيانات اللي على الجوال لحساب ثاني (مثلًا الجلسة انتهت بدون «تسجيل خروج»): ما تندمج في هذا الحساب.
    if (store.ownerUid != null && store.ownerUid != u.uid) {
      await store.wipeDevice();
      _sentProducts = {};
      _sentClaims = {};
      _sentName = null;
    }
    store.setOwner(u.uid);
    store.login(email: u.email ?? '', name: name ?? u.displayName);
    await pull();
  }

  // ─────────────────────────────── المزامنة ───────────────────────────────

  DocumentReference<Map<String, dynamic>> get _me => _db!.collection('users').doc(user!.uid);

  /// يجيب بيانات الحساب ويدمجها مع اللي على الجوال، ويرفع الناقص.
  Future<void> pull() async {
    if (!signedIn) return;
    _set(syncing: true);
    try {
      // التوكن (JWT) عمره ساعة ويتجدد لحاله؛ هنا نتأكد من السيرفر إن الحساب ما انحذف أو انوقف.
      if (!await _sessionValid()) return;
      final results = await Future.wait([_me.get(), _me.collection('products').get(), _me.collection('claims').get()]);
      final profile = (results[0] as DocumentSnapshot<Map<String, dynamic>>).data();
      // اللي يجي من السحابة ما نثق فيه كمسارات ملفات: الحقول هذي تنشال لو موجودة
      final remoteP = {for (final d in (results[1] as QuerySnapshot<Map<String, dynamic>>).docs) if (validId(d.id)) d.id: toCloud(d.data())};
      final remoteC = {for (final d in (results[2] as QuerySnapshot<Map<String, dynamic>>).docs) if (validId(d.id)) d.id: toCloud(d.data())};

      final remoteName = profile?['name'];
      if (remoteName is String && remoteName.isNotEmpty) store.setName(remoteName);

      if (store.isDemo) {
        // البيانات التجريبية ما ترتفع للسحابة: إذا الحساب فيه بيانات نعرضها بدالها
        if (remoteP.isNotEmpty || remoteC.isNotEmpty) store.replaceAll(remoteP.values, remoteC.values);
        _sentProducts = _snapshot(store.backupData()['products'] as List);
        _sentClaims = _snapshot(store.backupData()['claims'] as List);
        _sentName = store.userName;
      } else {
        // دمج: اللي في السحابة يغلب عند التشابه، واللي على الجوال بس يرتفع.
        // مسارات الصور ما تنحفظ في السحابة (مكانها على هذا الجوال بس)، فنرجّعها من النسخة اللي على الجوال.
        final local = store.backupData();
        final localP = {for (final j in local['products'] as List) (j as Map)['id'] as String: j.cast<String, dynamic>()};
        final localC = {for (final j in local['claims'] as List) (j as Map)['id'] as String: j.cast<String, dynamic>()};
        Map<String, dynamic> withPaths(Map<String, dynamic> remote, Map<String, dynamic>? mine, List<String> keys) =>
            {...remote, for (final k in keys) k: mine?[k]};
        final mergedP = {
          ...localP,
          for (final e in remoteP.entries) e.key: withPaths(e.value, localP[e.key], const ['invoiceImage', 'warrantyImage']),
        };
        final mergedC = {
          ...localC,
          for (final e in remoteC.entries) e.key: {...e.value, 'images': localC[e.key]?['images'] ?? const []},
        };
        _sentProducts = {for (final e in remoteP.entries) e.key: _enc(e.value)};
        _sentClaims = {for (final e in remoteC.entries) e.key: _enc(e.value)};
        _sentName = remoteName is String ? remoteName : null;
        store.replaceAll(mergedP.values, mergedC.values);
        await _pushOnce();
      }
      lastSync = DateTime.now();
      lastError = null;
    } catch (e) {
      lastError = '$e';
      debugPrint('Cloud.pull failed: ${e.runtimeType}');
    } finally {
      _set(syncing: false);
    }
  }

  /// الجلسة صالحة؟ يجدد التوكن من السيرفر؛ لو الحساب انحذف أو انوقف من مكان ثاني نطلّعه.
  Future<bool> _sessionValid() async {
    try {
      await user?.getIdToken();
      return true;
    } on FirebaseAuthException catch (e) {
      if (const {'user-disabled', 'user-not-found', 'user-token-expired', 'invalid-user-token'}.contains(e.code)) {
        lastError = e.code;
        _debounce?.cancel();
        _retry?.cancel();
        await _auth?.signOut(); // بدون رفع: السيرفر بيرفض أصلًا
        notifyListeners();
        return false;
      }
      rethrow;
    }
  }

  void _onStoreChange() {
    if (!signedIn || syncing) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 1), () => unawaited(_push()));
  }

  /// يرفع أي تعديل ما ارتفع للحين (يُستدعى قبل الخروج).
  Future<void> flush() async {
    if ((_debounce?.isActive ?? false) || pending) {
      _debounce?.cancel();
      await _push();
    }
  }

  /// فيه تعديلات على الجوال ما أكّدها السيرفر للحين؟
  bool get pending {
    if (!signedIn || store.isDemo) return false;
    final data = store.backupData();
    return !mapEquals(_snapshot(data['products'] as List), _sentProducts) ||
        !mapEquals(_snapshot(data['claims'] as List), _sentClaims) ||
        (_sentName != store.userName);
  }

  /// حالة فاتورة وحدة: السيرفر أكّدها، أو تنتظر النت، أو على الجوال بس.
  SaveResult statusOf(String productId) {
    if (!signedIn || store.isDemo) return SaveResult.local;
    final p = store.byId(productId);
    if (p == null) return SaveResult.local;
    final now = _snapshot([p.toJson()])[productId];
    return now != null && _sentProducts[productId] == now ? SaveResult.synced : SaveResult.pending;
  }

  /// يرفع الحين وينتظر تأكيد السيرفر — نستخدمه قبل ما نقول للمستخدم «تم».
  /// البيانات انحفظت على الجوال قبلها، فلو النت مقطوع ما يضيع شي: ترتفع لحالها لما يرجع.
  Future<SaveResult> saveNow() async {
    if (!signedIn || store.isDemo) return SaveResult.local;
    _debounce?.cancel();
    final ok = await _push();
    return ok && !pending ? SaveResult.synced : SaveResult.pending;
  }

  /// محاولة رفع وحدة بالمرة (بالترتيب)، عشان ما ترتفع نفس البيانات مرتين بنفس الوقت.
  Future<bool> _push() => _chain = _chain.then((_) => _pushOnce(), onError: (_) => _pushOnce());

  void _scheduleRetry() {
    _retry?.cancel();
    final delay = retryDelays[_failures.clamp(0, retryDelays.length - 1)];
    _failures++;
    _retry = Timer(delay, () {
      if (signedIn && pending) unawaited(_push());
    });
  }

  Future<bool> _pushOnce() async {
    if (!signedIn) return false;
    if (store.isDemo) return true; // ما نرفع البيانات التجريبية
    final data = store.backupData();
    final nowP = _snapshot(data['products'] as List);
    final nowC = _snapshot(data['claims'] as List);
    final ops = <void Function(WriteBatch)>[];
    void diff(String col, Map<String, String> sent, Map<String, String> now) {
      for (final e in now.entries) {
        // updatedAt من ساعة السيرفر: القواعد تستخدمه كحد للكتابة على نفس المستند (ضد الإغراق)
        if (sent[e.key] != e.value) ops.add((b) => b.set(_me.collection(col).doc(e.key), {...jsonDecode(e.value) as Map<String, dynamic>, 'updatedAt': FieldValue.serverTimestamp()}));
      }
      for (final id in sent.keys) {
        if (!now.containsKey(id)) ops.add((b) => b.delete(_me.collection(col).doc(id)));
      }
    }

    diff('products', _sentProducts, nowP);
    diff('claims', _sentClaims, nowC);
    if (_sentName != store.userName) {
      final name = store.userName;
      ops.add((b) => b.set(_me, {'name': name, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)));
    }
    if (ops.isEmpty) return true;
    try {
      await _commit(ops).timeout(serverTimeout);
      _sentProducts = nowP;
      _sentClaims = nowC;
      _sentName = store.userName;
      lastSync = DateTime.now();
      lastError = null;
      _failures = 0;
      _retry?.cancel();
      notifyListeners();
      return true;
    } catch (e) {
      lastError = e is TimeoutException ? 'timeout' : '$e';
      debugPrint('Cloud.push failed: ${e.runtimeType}');
      _scheduleRetry();
      notifyListeners();
      return false;
    }
  }

  /// لما يرجع المستخدم للتطبيق: نرفع اللي ما ارتفع (لو النت رجع وهو برا).
  void onResume() {
    if (signedIn && pending) {
      _failures = 0;
      unawaited(_push());
    }
  }

  /// Firestore يقبل 500 عملية بالدفعة الوحدة.
  Future<void> _commit(List<void Function(WriteBatch)> ops) async {
    for (var i = 0; i < ops.length; i += 450) {
      final batch = _db!.batch();
      for (final op in ops.skip(i).take(450)) {
        op(batch);
      }
      await batch.commit();
    }
  }

  static String _enc(Map<String, dynamic> j) => jsonEncode(j);

  /// اللي يرتفع للسحابة: بدون البيانات التجريبية، وبدون عناصر أرقامها أو قيمها غلط
  /// (عشان عنصر واحد خربان ما يطيّح الدفعة كلها)، وبدون مسارات الصور.
  static Map<String, String> _snapshot(List items) => {
        for (final j in items.cast<Map>())
          if (validId(j['id'] as String) && !DemoData.isDemoId(j['id'] as String) && _validNumbers(j)) j['id'] as String: jsonEncode(toCloud(j.cast<String, dynamic>())),
      };

  /// رقم المستند: أرقام (store.newId) بحد 64 — نفس القاعدة في firestore.rules.
  static bool validId(String id) => RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(id);

  static bool _validNumbers(Map j) {
    bool ok(Object? v, {bool nullable = false}) => v == null ? nullable : v is num && v.isFinite && v >= 0 && v <= 100000000;
    if (j.containsKey('price')) return ok(j['price']) && ok(j['vat'], nullable: true) && ((j['vat'] as num?) ?? 0) <= (j['price'] as num);
    return true;
  }

  /// نسخة السحابة من الفاتورة/الطلب: بدون مسارات الصور (الصور على الجوال بس — القاعدة 13).
  @visibleForTesting
  static Map<String, dynamic> toCloud(Map<String, dynamic> j) => {
        for (final e in j.entries)
          if (e.key != 'invoiceImage' && e.key != 'warrantyImage' && e.key != 'images' && e.key != 'updatedAt')
            e.key: e.key == 'reminders' && e.value is List ? [for (final r in (e.value as List).toSet()) if (const {1, 7, 30}.contains(r)) r] : e.value,
      };

  void _set({required bool syncing}) {
    this.syncing = syncing;
    notifyListeners();
  }
}

/// رسالة مفهومة لأخطاء تسجيل الدخول.
String authMessage(Object e) {
  if (e is RateLimited) return e.message;
  if (e is FirebaseAuthException) {
    return switch (e.code) {
      'invalid-email' => 'صيغة الإيميل غير صحيحة',
      'user-not-found' || 'wrong-password' || 'invalid-credential' || 'INVALID_LOGIN_CREDENTIALS' => 'الإيميل أو كلمة المرور غير صحيحة',
      'email-already-in-use' => 'هذا الإيميل مسجّل من قبل — سجّل دخول',
      'weak-password' => 'كلمة المرور ضعيفة — 8 أحرف على الأقل',
      'too-many-requests' => 'محاولات كثيرة، انتظر شوي وحاول مرة ثانية',
      'network-request-failed' => 'النت ضعيف أو مقطوع — جرّبنا 3 مرات. تأكد من اتصالك وحاول مرة ثانية',
      'user-disabled' => 'هذا الحساب موقوف',
      'requires-recent-login' => 'سجّل دخول من جديد وحاول مرة ثانية',
      _ => 'صار خطأ (${e.code})',
    };
  }
  return 'صار خطأ، حاول مرة ثانية';
}
